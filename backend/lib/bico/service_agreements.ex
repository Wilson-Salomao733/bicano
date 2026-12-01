defmodule Bico.ServiceAgreements do
  @moduledoc """
  Acordos de prestação de serviço entre contratante (dono do bico / requester) e contratado (worker).

  ## Política de disputa (MVP)

  Após o pagamento entrar em custódia (`paid_held`), **qualquer parte** pode abrir disputa.
  Não há auto-liberação por silêncio do contratante — isso exige regra de produto + jurídico.

  Recomendação futura: prazo + mediação humana + integração com chargeback/MED do PSP.
  """

  import Ecto.Query, warn: false

  alias Bico.Repo
  alias Bico.Chats
  alias Bico.Features
  alias Bico.Payments
  alias Bico.Payments.Intent
  alias Bico.Payments.Asaas.Charge, as: AsaasCharge
  alias Bico.Accounts.User
  alias Bico.Reviews
  alias Bico.ServiceAgreements.{Acceptance, Event, ServiceAgreement}

  @preloads [
    :acceptances,
    [reviews: :reviewer],
    :hirer,
    :provider,
    :conversation,
    :bico,
    :payment_intent
  ]

  # Contrato já bilateralmente aceito: pagamento em aberto ou serviço em curso não pode coexistir com o dono cancelando o anúncio pelo perfil.
  @bico_owner_cancellation_blocked_statuses ~w(
    awaiting_payment
    paid_held
    completed
    disputed
  )

  # Impede segunda proposta pelo contratante na mesma conversa enquanto a primeira estiver \"em uso\".
  @blocking_new_proposal_statuses ~w(
    pending_acceptance
    awaiting_payment
    paid_held
    completed
    disputed
  )

  @doc """
  Indica se o dono **não** pode encerrar o bico pelo perfil (status `cancelled`) por haver acordo já aceito pelas duas partes na fase de pagamento/execução.
  """
  def bico_owner_cancellation_blocked?(bico_id) do
    from(a in ServiceAgreement,
      where: a.bico_id == ^bico_id,
      where: a.status in ^@bico_owner_cancellation_blocked_statuses
    )
    |> Repo.exists?()
  end

  def conversation_has_blocking_proposal?(conversation_id) do
    from(a in ServiceAgreement,
      where: a.conversation_id == ^conversation_id,
      where: a.status in ^@blocking_new_proposal_statuses
    )
    |> Repo.exists?()
  end

  def fetch_for_participant(user_id, agreement_id) do
    query =
      from(a in ServiceAgreement,
        where: a.id == ^agreement_id,
        where: a.hirer_id == ^user_id or a.provider_id == ^user_id,
        preload: ^@preloads
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      agreement -> {:ok, agreement}
    end
  end

  def list_for_conversation(user_id, conversation_id) do
    with {:ok, _} <- Chats.fetch_participant_conversation(conversation_id, user_id) do
      rows =
        from(a in ServiceAgreement,
          where: a.conversation_id == ^conversation_id,
          order_by: [desc: a.inserted_at],
          preload: ^@preloads
        )
        |> Repo.all()
        |> Enum.map(&maybe_sync_psp_payment_status/1)

      {:ok, rows}
    end
  end

  @doc false
  # Front faz polling em `awaiting_payment`; consultamos o PSP correspondente.
  def maybe_sync_psp_payment_status(%ServiceAgreement{status: "awaiting_payment"} = agreement) do
    agreement = Repo.preload(agreement, :payment_intent)

    case agreement.payment_intent do
      %Intent{psp_provider: "asaas", psp_charge_id: charge_id} = intent
      when is_binary(charge_id) and charge_id != "" ->
        agreement
        |> maybe_backfill_asaas_qrcode(intent)
        |> sync_asaas_payment_status(charge_id)

      _ ->
        agreement
    end
  end

  def maybe_sync_psp_payment_status(agreement), do: agreement

  # Quando o adapter cria a cobrança, o QR Code PIX pode ainda não estar disponível
  # no mesmo instante (Asaas leva alguns segundos para gerar o copia-e-cola). Se
  # `pix_copy_and_paste` está nulo, tentamos buscar de novo aqui no polling — assim
  # a tela se "auto-cura" sem precisar recriar a cobrança.
  defp maybe_backfill_asaas_qrcode(agreement, %Intent{pix_copy_and_paste: code})
       when is_binary(code) and code != "" do
    agreement
  end

  defp maybe_backfill_asaas_qrcode(agreement, %Intent{psp_charge_id: charge_id} = intent)
       when is_binary(charge_id) and charge_id != "" do
    case AsaasCharge.get_pix_qrcode(charge_id) do
      {:ok, %{"payload" => payload} = qr} when is_binary(payload) and payload != "" ->
        payload_meta =
          Map.take(qr, ["payload", "expirationDate"]) |> Map.put_new("encodedImage", nil)

        existing = intent.last_psp_payload || %{}

        case intent
             |> Intent.update_changeset(%{
               pix_copy_and_paste: payload,
               last_psp_payload: Map.put(existing, "pixQrCode", payload_meta)
             })
             |> Repo.update() do
          {:ok, _} -> reload_agreement(agreement.id)
          _ -> agreement
        end

      _ ->
        agreement
    end
  end

  defp maybe_backfill_asaas_qrcode(agreement, _intent), do: agreement

  # Asaas considera o PIX pago quando o status é "RECEIVED" (creditado em conta) ou
  # "CONFIRMED" (cliente confirmou — pode ainda não ter caído em conta).
  # Adotamos qualquer um dos dois como prova de pagamento para liberar a custódia.
  defp sync_asaas_payment_status(agreement, charge_id) do
    case AsaasCharge.get(charge_id) do
      {:ok, %{"status" => status} = body} when status in ["RECEIVED", "CONFIRMED"] ->
        apply_capture_and_reload(agreement, charge_id, %{
          "payment_event" => %{
            "source" => "asaas_poll",
            "status" => status,
            "external_reference" => body["externalReference"]
          }
        })

      _ ->
        agreement
    end
  end

  defp apply_capture_and_reload(agreement, charge_id, meta) do
    case apply_psp_charge_captured(charge_id, meta) do
      {:ok, :updated} -> reload_agreement(agreement.id)
      {:ok, :noop} -> reload_agreement(agreement.id)
      _ -> agreement
    end
  end

  defp reload_agreement(id) do
    ServiceAgreement
    |> Repo.get!(id)
    |> Repo.preload(@preloads)
  end

  @doc """
  Somente o **contratante** (requester / dono do bico) cria o acordo.
  """
  def create_from_conversation(%User{} = hirer, conversation_id, attrs) when is_map(attrs) do
    with :ok <- Features.ensure_service_contracts_enabled() do
      create_from_conversation_enabled(hirer, conversation_id, attrs)
    end
  end

  defp create_from_conversation_enabled(%User{} = hirer, conversation_id, attrs)
       when is_map(attrs) do
    attrs = stringify_keys(attrs)

    with {:ok, conv} <- Chats.fetch_participant_conversation(conversation_id, hirer.id),
         true <- conv.requester_id == hirer.id,
         false <- conversation_has_blocking_proposal?(conv.id),
         {:ok, amount} <- parse_money(Map.get(attrs, "amount")) do
      fee_percent =
        Application.get_env(:bico, :default_agreement_fee_percent, "5.0")
        |> parse_fee_percent()
        |> Decimal.round(2)

      %ServiceAgreement{}
      |> ServiceAgreement.create_changeset(%{
        conversation_id: conv.id,
        bico_id: conv.bico_id,
        hirer_id: conv.requester_id,
        provider_id: conv.worker_id,
        amount: amount,
        fee_percent: fee_percent,
        service_address_text: Map.get(attrs, "service_address_text"),
        notes: Map.get(attrs, "notes"),
        status: "pending_acceptance"
      })
      |> Repo.insert()
      |> case do
        {:ok, agreement} ->
          agreement = Repo.preload(agreement, @preloads)
          _ = insert_event!(agreement, hirer.id, "agreement_created", %{status: agreement.status})
          {:ok, agreement}

        error ->
          error
      end
    else
      false ->
        {:error, :forbidden}

      true ->
        {:error, :conversation_has_active_agreement}

      {:error, _} = err ->
        err
    end
  end

  def accept(%User{} = actor, agreement_id, meta) when is_map(meta) do
    with :ok <- Features.ensure_service_contracts_enabled() do
      accept_enabled(actor, agreement_id, meta)
    end
  end

  defp accept_enabled(%User{} = actor, agreement_id, meta) when is_map(meta) do
    Repo.transaction(fn ->
      agreement =
        ServiceAgreement
        |> where([a], a.id == ^agreement_id)
        |> where([a], a.hirer_id == ^actor.id or a.provider_id == ^actor.id)
        |> lock("FOR UPDATE")
        |> preload(^@preloads)
        |> Repo.one()

      cond do
        is_nil(agreement) ->
          Repo.rollback(:not_found)

        agreement.status != "pending_acceptance" ->
          Repo.rollback(:invalid_state)

        true ->
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          changeset =
            Acceptance.changeset(%Acceptance{}, %{
              service_agreement_id: agreement.id,
              user_id: actor.id,
              accepted_at: now,
              accept_ip: Map.get(meta, :ip),
              accept_user_agent: Map.get(meta, :user_agent)
            })

          case Repo.insert(changeset) do
            {:ok, _} ->
              agreement = Repo.preload(agreement, [:acceptances], force: true)

              if both_parties_accepted?(agreement) do
                agreement = Repo.preload(agreement, [:bico], force: true)

                case finalize_mutual_accept!(agreement, actor.id) do
                  {:ok, updated} -> updated
                  {:error, reason} -> Repo.rollback(reason)
                end
              else
                _ = insert_event!(agreement, actor.id, "acceptance_recorded", %{})
                agreement
              end

            {:error, %Ecto.Changeset{} = cs} ->
              if acceptance_conflict?(cs) do
                Repo.rollback(:already_accepted)
              else
                Repo.rollback(cs)
              end
          end
      end
    end)
    |> case do
      {:ok, ag} -> {:ok, ag}
      {:error, reason} -> {:error, reason}
    end
  end

  def cancel(%User{} = actor, agreement_id) do
    with :ok <- Features.ensure_service_contracts_enabled() do
      cancel_enabled(actor, agreement_id)
    end
  end

  defp cancel_enabled(%User{} = actor, agreement_id) do
    Repo.transaction(fn ->
      agreement =
        ServiceAgreement
        |> where([a], a.id == ^agreement_id)
        |> lock("FOR UPDATE")
        |> preload(^@preloads)
        |> Repo.one()

      cond do
        is_nil(agreement) ->
          Repo.rollback(:not_found)

        agreement.hirer_id != actor.id ->
          Repo.rollback(:forbidden)

        agreement.status not in ["pending_acceptance", "awaiting_payment"] ->
          Repo.rollback(:invalid_state)

        true ->
          {:ok, updated} =
            agreement
            |> ServiceAgreement.transition_changeset(%{
              status: "cancelled_before_pay"
            })
            |> Repo.update()

          _ = insert_event!(updated, actor.id, "cancelled_before_pay", %{})

          updated
      end
    end)
    |> case do
      {:ok, ag} -> {:ok, ag}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Contratante confirma conclusão; libera valores via adapter PSP (`release_fields`).

  Estado final `released`.
  """
  def confirm_completion(%User{} = hirer, agreement_id) do
    with :ok <- Features.ensure_service_contracts_enabled() do
      confirm_completion_enabled(hirer, agreement_id)
    end
  end

  defp confirm_completion_enabled(%User{} = hirer, agreement_id) do
    Repo.transaction(fn ->
      agreement =
        ServiceAgreement
        |> where([a], a.id == ^agreement_id)
        |> lock("FOR UPDATE")
        |> preload(^@preloads)
        |> Repo.one()

      cond do
        is_nil(agreement) ->
          Repo.rollback(:not_found)

        agreement.hirer_id != hirer.id ->
          Repo.rollback(:forbidden)

        agreement.status != "paid_held" ->
          Repo.rollback(:invalid_state)

        is_nil(agreement.payment_intent) ->
          Repo.rollback(:payment_intent_missing)

        true ->
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          {:ok, agreement} =
            agreement
            |> ServiceAgreement.transition_changeset(%{
              status: "completed",
              completed_at: now
            })
            |> Repo.update()

          _ = insert_event!(agreement, hirer.id, "work_marked_completed", %{})

          case Payments.release_intent!(agreement, agreement.payment_intent) do
            {:ok, intent} ->
              {:ok, released_agreement} =
                agreement
                |> ServiceAgreement.transition_changeset(%{
                  status: "released",
                  released_at: now
                })
                |> Repo.update()

              _ =
                insert_event!(released_agreement, hirer.id, "payout_released_via_adapter", %{
                  intent_id: intent.id
                })

              Repo.preload(released_agreement, @preloads, force: true)

            {:error, reason} ->
              Repo.rollback(reason)
          end
      end
    end)
    |> case do
      {:ok, ag} -> {:ok, ag}
      {:error, reason} -> {:error, reason}
    end
  end

  def open_dispute(%User{} = actor, agreement_id, notes) when is_binary(notes) do
    with :ok <- Features.ensure_service_contracts_enabled() do
      open_dispute_enabled(actor, agreement_id, notes)
    end
  end

  defp open_dispute_enabled(%User{} = actor, agreement_id, notes) when is_binary(notes) do
    Repo.transaction(fn ->
      agreement =
        ServiceAgreement
        |> where([a], a.id == ^agreement_id)
        |> where([a], a.hirer_id == ^actor.id or a.provider_id == ^actor.id)
        |> lock("FOR UPDATE")
        |> preload(^@preloads)
        |> Repo.one()

      cond do
        is_nil(agreement) ->
          Repo.rollback(:not_found)

        agreement.status not in ["paid_held", "awaiting_payment"] ->
          Repo.rollback(:invalid_state)

        true ->
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          {:ok, updated} =
            agreement
            |> ServiceAgreement.transition_changeset(%{
              status: "disputed",
              disputed_at: now,
              dispute_notes: notes
            })
            |> Repo.update()

          if intent = agreement.payment_intent do
            case Repo.update(
                   Bico.Payments.Intent.update_changeset(intent, %{
                     status: "failed",
                     last_psp_payload: %{reason: :user_dispute}
                   })
                 ) do
              {:ok, _} ->
                :ok

              {:error, cs} ->
                Repo.rollback(cs)
            end
          end

          _ =
            insert_event!(updated, actor.id, "dispute_opened", %{
              notes: String.slice(notes, 0, 200)
            })

          Repo.preload(updated, @preloads, force: true)
      end
    end)
    |> case do
      {:ok, ag} -> {:ok, ag}
      {:error, reason} -> {:error, reason}
    end
  end

  defp finalize_mutual_accept!(%ServiceAgreement{} = agreement, actor_id) do
    hirer = Repo.get!(User, agreement.hirer_id)
    provider = Repo.get!(User, agreement.provider_id)

    with :ok <- assert_identity_ready(hirer),
         :ok <- assert_identity_ready(provider),
         {:ok, agreement} <- persist_awaiting_payment_snapshot(agreement, hirer, provider),
         {:ok, agreement} <- finalize_psp_alignment(agreement, actor_id) do
      {:ok, agreement}
    end
  end

  defp persist_awaiting_payment_snapshot(
         %ServiceAgreement{} = agreement,
         %User{} = hirer,
         %User{} = provider
       ) do
    snapshot_text = build_snapshot_body(agreement, hirer, provider)
    snapshot_hash = hash_snapshot(snapshot_text)

    agreement
    |> ServiceAgreement.transition_changeset(%{
      status: "awaiting_payment",
      snapshot_text: snapshot_text,
      snapshot_hash: snapshot_hash
    })
    |> Repo.update()
  end

  defp finalize_psp_alignment(%ServiceAgreement{} = agreement, actor_id) do
    agreement = Repo.preload(agreement, [:hirer])
    intent = Payments.ensure_payment_intent!(agreement)

    case Payments.sync_intent!(
           %{agreement | payment_intent: intent},
           intent
         ) do
      {:ok, _synced_intent} ->
        agreement =
          Repo.get!(ServiceAgreement, agreement.id)
          |> Repo.preload(@preloads)

        _ = insert_event!(agreement, actor_id, "transitioned_to_awaiting_payment", %{})
        {:ok, agreement}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp assert_identity_ready(%User{} = user) do
    cond do
      not identity_complete?(user) ->
        {:error, :identity_incomplete}

      not pix_receive_key_ready?(user) ->
        {:error, :pix_receive_key_missing}

      true ->
        :ok
    end
  end

  defp pix_receive_key_ready?(%User{pix_receive_key: k}) when is_binary(k) do
    String.length(String.trim(k)) >= 5
  end

  defp pix_receive_key_ready?(_), do: false

  defp identity_complete?(%User{cpf: cpf, date_of_birth: dob}) do
    cpf_digits =
      cond do
        is_binary(cpf) -> cpf |> String.trim() |> String.replace(~r/\D/, "")
        true -> ""
      end

    (is_binary(cpf_digits) and byte_size(cpf_digits) == 11 and Bico.CPF.valid_digits?(cpf_digits)) &&
      match?(%Date{}, dob)
  end

  defp both_parties_accepted?(%ServiceAgreement{} = agreement) do
    user_ids =
      agreement.acceptances
      |> Enum.map(& &1.user_id)
      |> MapSet.new()

    MapSet.member?(user_ids, agreement.hirer_id) &&
      MapSet.member?(user_ids, agreement.provider_id)
  end

  defp build_snapshot_body(
         %ServiceAgreement{} = agreement,
         %User{} = hirer,
         %User{} = provider
       ) do
    bico_address =
      case agreement.bico do
        %Bico.Jobs.BicoJob{address_text: text} when is_binary(text) -> text
        _ -> ""
      end

    address = agreement.service_address_text || bico_address || ""

    """
    TERMO REFERENCIAL DE PRESTAÇÃO DE SERVIÇO (VERSÃO DIGITAL MVP)

    Esta minuta registra um acordo bilateral entre usuários registrados na plataforma Bicano — não substitui
    revisão jurídica personalizada nem consulta tributária.

    Identificação do serviço
    -----------------------------
    Observações: #{agreement.notes || ""}

    Endereço de execução: #{address}

    Valor combinado (R$): #{Decimal.round(Decimal.new(to_string(agreement.amount)), 2)}
    Percentual da plataforma (sobre o valor líquido após taxas do PSP): #{Decimal.round(Decimal.new(to_string(agreement.fee_percent)), 2)}%

    Partes e documentos declarados pelo contratante
    -----------------------------
    Contratante: #{hirer.name}
    CPF: #{format_digits(hirer.cpf)}
    Data de nascimento: #{format_dob(hirer.date_of_birth)}

    Prestador declarado pela contraparte
    -----------------------------
    Contratado: #{provider.name}
    CPF: #{format_digits(provider.cpf)}
    Data de nascimento: #{format_dob(provider.date_of_birth)}
    -----------------------------
    Ao aceitar este termo dentro do aplicativo, cada parte registra aceite datado mantido pela plataforma
    apenas para fins de auditoria tecnológica.
    """
    |> String.trim()
  end

  defp hash_snapshot(snapshot_text) when is_binary(snapshot_text) do
    :crypto.hash(:sha256, snapshot_text)
    |> Base.encode16(case: :lower)
  end

  defp insert_event!(%ServiceAgreement{id: aid}, actor_user_id, kind, payload) do
    %Event{}
    |> Event.changeset(%{
      service_agreement_id: aid,
      actor_user_id: actor_user_id,
      kind: kind,
      payload: payload
    })
    |> Repo.insert!()
  end

  defp parse_money(nil), do: {:error, :invalid_amount}

  defp parse_money(%Decimal{} = d), do: {:ok, d}

  defp parse_money(value) when is_binary(value) do
    trimmed = String.trim(value)

    case Decimal.parse(String.replace(trimmed, ",", ".")) do
      {decimal, _} -> {:ok, decimal}
      :error -> {:error, :invalid_amount}
    end
  end

  defp parse_money(value) when is_integer(value) or is_float(value),
    do: parse_money(to_string(value))

  defp parse_fee_percent(nil), do: Decimal.new("5.0")

  defp parse_fee_percent(%Decimal{} = d), do: d

  defp parse_fee_percent(value) when is_binary(value) do
    case Decimal.parse(String.trim(String.replace(value, ",", "."))) do
      {decimal, _} -> decimal
      :error -> Decimal.new("5.0")
    end
  end

  defp parse_fee_percent(value),
    do: value |> to_string() |> parse_fee_percent()

  defp stringify_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} when is_binary(k) -> {k, v}
    end)
    |> Map.new()
  end

  defp acceptance_conflict?(%Ecto.Changeset{} = cs) do
    Enum.any?(cs.errors, fn
      {_field, {_msg, opts}} -> opts[:constraint] == :unique
      _ -> false
    end)
  end

  defp format_digits(nil), do: "(não informado)"

  defp format_digits(cpf) when is_binary(cpf) do
    case Bico.CPF.normalize_digits(cpf) do
      {:ok, digits} ->
        "#{String.slice(digits, 0, 3)}.#{String.slice(digits, 3, 3)}." <>
          "#{String.slice(digits, 6, 3)}-#{String.slice(digits, 9, 2)}"

      :error ->
        "(inválido)"
    end
  end

  defp format_dob(%Date{} = d), do: Date.to_iso8601(d)
  defp format_dob(_), do: "(não informado)"

  @doc """
  Idempotente: marca acordo `paid_held` quando o PSP confirma captura/aprovação
  para o `psp_charge_id` guardado em `payment_intents` (Asaas `pay_*`, etc.).
  """
  def apply_psp_charge_captured(psp_charge_id, webhook_meta \\ %{})
      when is_binary(psp_charge_id) and is_map(webhook_meta) do
    Repo.transaction(fn ->
      intent =
        from(i in Intent,
          where: i.psp_charge_id == ^psp_charge_id,
          lock: "FOR UPDATE"
        )
        |> Repo.one()

      cond do
        is_nil(intent) ->
          Repo.rollback(:not_found)

        intent.status == "paid" ->
          :noop

        true ->
          agreement =
            from(a in ServiceAgreement,
              where: a.id == ^intent.service_agreement_id,
              lock: "FOR UPDATE"
            )
            |> preload(:payment_intent)
            |> Repo.one!()

          if agreement.status != "awaiting_payment" do
            Repo.rollback(:invalid_state)
          end

          merged_payload = Map.merge(intent.last_psp_payload || %{}, webhook_meta)

          {:ok, intent} =
            intent
            |> Intent.update_changeset(%{status: "paid", last_psp_payload: merged_payload})
            |> Repo.update()

          {:ok, agreement} =
            agreement
            |> ServiceAgreement.transition_changeset(%{status: "paid_held"})
            |> Repo.update()

          _ =
            insert_event!(agreement, nil, "payment_received_psp", %{
              intent_id: intent.id,
              psp_charge_id: psp_charge_id
            })

          :updated
      end
    end)
    |> case do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  def public_summary(%ServiceAgreement{} = agreement) do
    %{
      id: agreement.id,
      conversation_id: agreement.conversation_id,
      bico_id: agreement.bico_id,
      hirer_id: agreement.hirer_id,
      provider_id: agreement.provider_id,
      amount: agreement.amount,
      fee_percent: agreement.fee_percent,
      status: agreement.status,
      service_address_text: agreement.service_address_text,
      notes: agreement.notes,
      snapshot_hash: agreement.snapshot_hash,
      completed_at: agreement.completed_at,
      released_at: agreement.released_at,
      disputed_at: agreement.disputed_at,
      dispute_notes: agreement.dispute_notes,
      acceptances:
        Enum.map(agreement.acceptances || [], fn a ->
          %{
            user_id: a.user_id,
            accepted_at: a.accepted_at
          }
        end),
      reviews: Enum.map(agreement.reviews || [], &Reviews.public_review/1),
      payment_intent: intent_summary(agreement.payment_intent)
    }
  end

  defp intent_summary(nil), do: nil

  defp intent_summary(%Intent{} = intent) do
    p = intent.last_psp_payload || %{}
    asaas = Map.get(p, "asaas") || %{}

    %{
      id: intent.id,
      status: intent.status,
      amount_gross: intent.amount_gross,
      platform_fee_amount: intent.platform_fee_amount,
      recipient_net_amount: intent.recipient_net_amount,
      psp_provider: intent.psp_provider,
      pix_copy_and_paste: intent.pix_copy_and_paste,
      pix_ticket_url: Map.get(asaas, "invoiceUrl")
    }
  end
end
