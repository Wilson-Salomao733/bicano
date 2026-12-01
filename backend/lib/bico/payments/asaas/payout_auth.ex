defmodule Bico.Payments.Asaas.PayoutAuth do
  @moduledoc """
  Decisão de autorização para o webhook **Validação de saque via Webhook** da
  Asaas (Segurança → Validação de saque).

  Fluxo:

    1. BICO chama `POST /transfers` para repassar ao prestador.
    2. Cerca de 5s depois, Asaas faz `POST` para a URL configurada com o
       payload da transferência (mesmo formato do retorno de criação).
    3. Aqui validamos contra o estado interno (`payment_intents` +
       `service_agreements`) e respondemos `APPROVED` ou `REFUSED`.

  Regras de aprovação (todas precisam bater):

    * `operationType == "PIX"` (não autorizamos pagar conta, recarga, TED, etc.)
    * `externalReference` aponta para um `Intent` que existe.
    * `Intent.psp_provider == "asaas"` e tem `psp_charge_id` (cobrança paga).
    * `ServiceAgreement` está em estado pós-pagamento
      (`paid_held | completed | released`).
    * `value` bate com `Intent.recipient_net_amount` (tolerância de 1 centavo
      por arredondamento).

  Validação **opcional** (loga aviso mas não recusa):

    * `pixAddressKey` bate com a chave cadastrada. O Asaas omite/oculta esse
      campo no payload do webhook de validação em alguns casos por motivo de
      segurança; como `externalReference` é o UUID privado do `Intent`
      (gerado pelo BICO), uma transferência só pode existir se foi nós que
      a criamos via `POST /transfers`.

  Se algum check obrigatório falhar, retornamos `REFUSED` com motivo curto.

  Docs: https://docs.asaas.com/docs/mecanismo-para-validacao-de-saque-via-webhooks
  """

  require Logger

  alias Bico.Payments.Asaas.PixKey
  alias Bico.Payments.Intent
  alias Bico.Repo
  alias Bico.ServiceAgreements.ServiceAgreement

  @valid_agreement_statuses ~w(paid_held completed released)
  @cent Decimal.new("0.01")

  @typedoc "Resposta no formato esperado pela Asaas."
  @type decision ::
          %{status: :approved}
          | %{status: :refused, refuse_reason: String.t()}

  @doc """
  Recebe o payload bruto da Asaas (a `transfer`) e retorna a decisão.

  Sempre devolve uma `decision` — nunca lança. Em casos de erro inesperado,
  recusamos por segurança ("fail safe" para não liberar saque que não
  reconhecemos).
  """
  @spec authorize(map()) :: decision()
  def authorize(payload) when is_map(payload) do
    Logger.info("asaas payout-authorize payload: #{summarize(payload)}")

    with {:ok, ext_ref} <- fetch_external_reference(payload),
         :ok <- ensure_pix_operation(payload),
         {:ok, intent} <- load_intent(ext_ref),
         {:ok, agreement} <- load_agreement(intent),
         :ok <- ensure_paid(intent),
         :ok <- ensure_agreement_status(agreement),
         :ok <- ensure_value_matches(intent, payload) do
      check_pix_key(agreement, payload, intent)

      Logger.info(
        "asaas payout authorized intent=#{intent.id} value=#{payload["value"]} agreement=#{agreement.id}"
      )

      approved()
    else
      {:refused, reason} ->
        Logger.warning("asaas payout refused: #{reason}")
        refused(reason)

      {:error, reason} ->
        Logger.warning("asaas payout refused (internal): #{inspect(reason)}")
        refused("Transferência não reconhecida pelo Bicano.")
    end
  end

  def authorize(_), do: refused("Payload inválido.")

  # ---- guards ----

  defp fetch_external_reference(%{"externalReference" => ref}) when is_binary(ref) and ref != "",
    do: {:ok, ref}

  defp fetch_external_reference(_),
    do: {:refused, "externalReference ausente no payload."}

  defp ensure_pix_operation(%{"operationType" => op}) when is_binary(op) do
    case String.upcase(op) do
      "PIX" -> :ok
      other -> {:refused, "Tipo de saque nao autorizado pelo Bicano (#{other})."}
    end
  end

  defp ensure_pix_operation(_),
    do: {:refused, "operationType ausente; so autorizamos PIX."}

  defp load_intent(ext_ref) do
    case Repo.get(Intent, ext_ref) do
      %Intent{psp_provider: "asaas"} = intent -> {:ok, intent}
      %Intent{psp_provider: other} -> {:refused, "Intent não-Asaas (#{other})."}
      nil -> {:refused, "Intent #{ext_ref} não encontrada."}
    end
  end

  defp load_agreement(%Intent{service_agreement_id: agreement_id}) do
    case Repo.get(ServiceAgreement, agreement_id) do
      %ServiceAgreement{} = a -> {:ok, Repo.preload(a, :provider)}
      nil -> {:refused, "Acordo #{agreement_id} não encontrado."}
    end
  end

  defp ensure_paid(%Intent{psp_charge_id: id}) when is_binary(id) and id != "", do: :ok
  defp ensure_paid(_), do: {:refused, "Intent sem cobrança paga vinculada."}

  defp ensure_agreement_status(%ServiceAgreement{status: status}) do
    if status in @valid_agreement_statuses do
      :ok
    else
      {:refused, "Acordo em estado inválido para repasse (#{status})."}
    end
  end

  defp ensure_value_matches(%Intent{recipient_net_amount: net}, %{"value" => value}) do
    expected = to_decimal(net)
    received = to_decimal(value)

    if Decimal.compare(Decimal.abs(Decimal.sub(expected, received)), @cent) in [:lt, :eq] do
      :ok
    else
      {:refused, "Valor #{received} difere do repasse esperado #{expected}."}
    end
  end

  defp ensure_value_matches(_, _), do: {:refused, "Valor ausente no payload."}

  # ---- soft check (loga mas nao recusa) ----

  # O webhook do Asaas pode omitir a chave PIX por seguranca / mascarar como
  # `***`. Como `externalReference` ja eh o UUID privado da intent, nao da
  # para forjar uma transferencia que case com nossa base. Logamos a
  # divergencia para investigacao mas nao bloqueamos o repasse.
  defp check_pix_key(%ServiceAgreement{provider: provider}, payload, intent) do
    provider_key = provider && Map.get(provider, :pix_receive_key)
    received_key = extract_received_key(payload)
    received_type = extract_received_type(payload)

    case {provider_key, received_key} do
      {nil, _} ->
        Logger.warning(
          "asaas payout pix_key check skipped: prestador sem chave (intent=#{intent.id})"
        )

      {"", _} ->
        Logger.warning(
          "asaas payout pix_key check skipped: prestador sem chave (intent=#{intent.id})"
        )

      {_, nil} ->
        Logger.info(
          "asaas payout pix_key check skipped: payload sem chave PIX legivel (intent=#{intent.id})"
        )

      {provider_key, received} ->
        case PixKey.infer(provider_key) do
          {:ok, {expected_type, expected_value}} ->
            if normalize(expected_value) == normalize(received) do
              :ok
            else
              Logger.warning(
                "asaas payout pix_key mismatch (soft) intent=#{intent.id} expected_type=#{expected_type} received_type=#{received_type}"
              )
            end

          {:error, reason} ->
            Logger.warning(
              "asaas payout pix_key infer failed (soft) intent=#{intent.id} reason=#{inspect(reason)}"
            )
        end
    end

    :ok
  end

  defp extract_received_key(payload) do
    [
      payload["pixAddressKey"],
      get_in(payload, ["bankAccount", "pixAddressKey"]),
      get_in(payload, ["pixData", "key"]),
      get_in(payload, ["pixAddress", "key"])
    ]
    |> Enum.find(&valid_key?/1)
  end

  defp extract_received_type(payload) do
    [
      payload["pixAddressKeyType"],
      get_in(payload, ["bankAccount", "pixAddressKeyType"]),
      get_in(payload, ["pixData", "keyType"]),
      get_in(payload, ["pixAddress", "keyType"])
    ]
    |> Enum.find(&valid_key?/1)
  end

  defp valid_key?(v) when is_binary(v), do: String.trim(v) != "" and not String.contains?(v, "*")
  defp valid_key?(_), do: false

  # ---- helpers ----

  defp to_decimal(%Decimal{} = d), do: d
  defp to_decimal(v) when is_float(v), do: Decimal.from_float(v) |> Decimal.round(2)
  defp to_decimal(v) when is_integer(v), do: Decimal.new(v)
  defp to_decimal(v) when is_binary(v), do: Decimal.new(v)
  defp to_decimal(_), do: Decimal.new("0")

  defp normalize(v) when is_binary(v), do: v |> String.trim() |> String.downcase()
  defp normalize(_), do: ""

  defp approved, do: %{status: :approved}
  defp refused(reason), do: %{status: :refused, refuse_reason: reason}

  # Resumo do payload (sem o objeto inteiro) para ajudar a depurar formatos
  # diferentes do que o Asaas envia. Logamos apenas chaves comuns.
  defp summarize(payload) do
    keys = ~w(
      id event status operationType type value netValue
      externalReference pixAddressKey pixAddressKeyType
    )

    keys
    |> Enum.map(fn k -> "#{k}=#{inspect(payload[k])}" end)
    |> Enum.join(" ")
  end
end
