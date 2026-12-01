defmodule Bico.Payments.Adapters.Asaas do
  @moduledoc """
  Adapter PSP **Asaas** (Brasil) — cobrança PIX + repasse PIX out direto para
  chave externa do prestador. Sem chave RSA, sem sub-conta, sem onboarding KYC.

  Fluxo:

    1. `sync_intent_fields/2` → garante customer Asaas para o `hirer`, cria
       `POST /payments` (PIX, vencimento amanhã), busca QR Code copia-e-cola
       e devolve campos para o `Bico.Payments.Intent`.
    2. `release_fields/2` → após o cliente pagar (webhook
       `PAYMENT_RECEIVED`), calcula a comissão da plataforma sobre o líquido
       e dispara `POST /transfers` (PIX) para a chave do prestador. Sandbox:
       use `ASAAS_SKIP_PAYOUT=true` para apenas marcar `released`.
    3. `verify_webhook_secret?/1` → delega ao `Bico.Payments.Asaas.Webhook`
       (compara header `asaas-access-token` em tempo constante).

  Docs: https://docs.asaas.com/reference/api
  """

  @behaviour Bico.Payments.Adapter

  alias Bico.Accounts.User
  alias Bico.CPF
  alias Bico.Payments.Asaas.Charge
  alias Bico.Payments.Asaas.Customer
  alias Bico.Payments.Asaas.PixKey
  alias Bico.Payments.Asaas.Transfer
  alias Bico.Payments.Asaas.Webhook
  alias Bico.Payments.Intent
  alias Bico.ServiceAgreements.ServiceAgreement

  @provider "asaas"

  @impl true
  def sync_intent_fields(%ServiceAgreement{} = agreement, %Intent{} = intent) do
    with {:ok, _} <- assert_api_key(),
         {:ok, customer_id} <- Customer.ensure_for_hirer(agreement.hirer),
         {:ok, payment} <- create_or_refresh_charge(intent, customer_id),
         {:ok, qrcode} <- maybe_get_qrcode(payment) do
      {:ok, build_intent_fields(payment, qrcode)}
    end
  end

  @impl true
  def release_fields(%ServiceAgreement{} = agreement, %Intent{} = intent) do
    provider = agreement.provider

    cond do
      is_nil(provider) ->
        {:error, :provider_missing}

      blank?(provider.pix_receive_key) ->
        {:error, :pix_receive_key_missing}

      blank?(intent.psp_charge_id) ->
        {:error, :psp_charge_id_missing}

      true ->
        do_release(agreement, intent, provider)
    end
  end

  @impl true
  def verify_webhook_secret?(%Plug.Conn{} = conn), do: Webhook.verify_token?(conn)
  def verify_webhook_secret?(_), do: false

  # ---- charge creation ----

  defp create_or_refresh_charge(%Intent{psp_charge_id: id}, _customer_id)
       when is_binary(id) and id != "" do
    Charge.get(id)
  end

  defp create_or_refresh_charge(%Intent{} = intent, customer_id) do
    Charge.create_pix(
      customer: customer_id,
      value: intent.amount_gross,
      external_reference: intent.id,
      due_date: Date.utc_today() |> Date.add(1),
      description: "Bicano — acordo de serviço #{String.slice(to_string(intent.id), 0, 8)}",
      idempotency_key: intent.id
    )
  end

  defp maybe_get_qrcode(%{"id" => id, "billingType" => "PIX"} = _payment)
       when is_binary(id) do
    case Charge.get_pix_qrcode(id) do
      {:ok, qr} -> {:ok, qr}
      # QR code pode ainda não estar disponível imediatamente; segue sem.
      {:error, _} -> {:ok, %{}}
    end
  end

  defp maybe_get_qrcode(_), do: {:ok, %{}}

  defp build_intent_fields(payment, qrcode) do
    asaas_id = payment["id"] |> to_string()

    intent_status =
      case payment["status"] |> to_string() do
        s when s in ~w(CONFIRMED RECEIVED RECEIVED_IN_CASH) -> "paid"
        _ -> "awaiting_payment"
      end

    %{
      status: intent_status,
      psp_provider: @provider,
      psp_order_id: asaas_id,
      psp_charge_id: asaas_id,
      pix_copy_and_paste: Map.get(qrcode, "payload"),
      last_psp_payload: %{
        "asaas" =>
          Map.take(payment, [
            "id",
            "status",
            "value",
            "netValue",
            "billingType",
            "dueDate",
            "dateCreated",
            "externalReference",
            "invoiceUrl"
          ]),
        "pixQrCode" =>
          Map.take(qrcode, ["payload", "expirationDate"]) |> Map.put_new("encodedImage", nil)
      }
    }
  end

  # ---- release / payout ----

  defp do_release(%ServiceAgreement{} = agreement, %Intent{} = intent, %User{} = provider) do
    with {:ok, payment} <- Charge.get(intent.psp_charge_id),
         {:ok, net_received} <- net_received(payment),
         {:ok, {pix_type, pix_value}} <- PixKey.infer(provider.pix_receive_key),
         {:ok, platform_cut, provider_amt} <-
           split_platform_fee(net_received, agreement.fee_percent) do
      if skip_payout?() do
        {:ok,
         success_fields(intent, payment, net_received, platform_cut, provider_amt, %{
           "skipped" => true,
           "note" => "ASAAS_SKIP_PAYOUT"
         })}
      else
        case Transfer.create_pix(
               value: provider_amt,
               pix_address_key: pix_value,
               pix_address_key_type: pix_type,
               description: "Bicano — repasse acordo #{intent.id}",
               external_reference: intent.id,
               idempotency_key: intent.id <> "_payout"
             ) do
          {:ok, body} ->
            {:ok,
             success_fields(intent, payment, net_received, platform_cut, provider_amt, %{
               "asaas_transfer" => Map.take(body, ["id", "status", "value", "netValue"])
             })}

          {:error, _} = err ->
            err
        end
      end
    end
  end

  defp net_received(%{"netValue" => net}) when is_number(net) do
    {:ok, Decimal.new(:erlang.float_to_binary(net * 1.0, decimals: 2))}
  end

  defp net_received(%{"netValue" => net}) when is_binary(net) do
    {:ok, Decimal.new(net)}
  end

  defp net_received(%{"value" => value}) when is_number(value) do
    # fallback p/ sandbox quando netValue ainda não veio populado
    {:ok, Decimal.new(:erlang.float_to_binary(value * 1.0, decimals: 2))}
  end

  defp net_received(_), do: {:error, :asaas_net_value_missing}

  defp split_platform_fee(settlement, fee_percent) do
    pct =
      case fee_percent do
        nil -> Decimal.new("0")
        %Decimal{} = d -> d
        v -> Decimal.new(to_string(v))
      end

    platform_cut =
      settlement
      |> Decimal.mult(Decimal.div(pct, Decimal.new("100")))
      |> Decimal.round(2)

    provider_amt = settlement |> Decimal.sub(platform_cut) |> Decimal.round(2)

    if Decimal.compare(provider_amt, Decimal.new("0")) == :gt do
      {:ok, platform_cut, provider_amt}
    else
      {:error, :payout_amount_non_positive}
    end
  end

  defp success_fields(intent, payment, settlement, platform_cut, provider_amt, extra) do
    base = intent.last_psp_payload || %{}

    payout_meta = %{
      "settlement_after_asaas_fees" => Decimal.to_string(settlement),
      "platform_fee_actual" => Decimal.to_string(platform_cut),
      "provider_payout_amount" => Decimal.to_string(provider_amt),
      "source_payment_id" => intent.psp_charge_id
    }

    %{
      status: "released",
      platform_fee_amount: platform_cut,
      recipient_net_amount: provider_amt,
      last_psp_payload:
        base
        |> Map.put("payout", Map.merge(payout_meta, extra))
        |> Map.put("asaas_payment_at_payout", payment_slice(payment))
    }
  end

  defp payment_slice(%{} = payment) do
    Map.take(payment, ["id", "status", "value", "netValue", "billingType"])
  end

  # ---- helpers ----

  defp assert_api_key do
    case Application.get_env(:bico, :asaas_api_key) do
      v when is_binary(v) and v != "" -> {:ok, :present}
      _ -> {:error, :asaas_api_key_missing}
    end
  end

  defp skip_payout? do
    Application.get_env(:bico, :asaas_skip_payout, true) == true
  end

  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(v) when is_binary(v), do: String.trim(v) == ""
  defp blank?(_), do: false

  # CPF.normalize_digits referenced indirectly through PixKey.infer to keep arity.
  _ = CPF
end
