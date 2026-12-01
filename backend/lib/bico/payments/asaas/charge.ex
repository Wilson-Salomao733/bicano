defmodule Bico.Payments.Asaas.Charge do
  @moduledoc """
  Cobranças (payments) Asaas — foco em PIX (`billingType: "PIX"`).

  Fluxo típico:
    1. `create_pix/1` → cria a cobrança e retorna o payment (id, status, dueDate…).
    2. `get_pix_qrcode/1` → obtém o copia-e-cola (`payload`) e a imagem base64.
    3. `get/1` para consultar status (poll) — Asaas também dispara webhook
       (`PAYMENT_RECEIVED`) quando o cliente paga.

  Docs:
    * Criar cobrança: https://docs.asaas.com/reference/criar-novo-pagamento
    * QR Code PIX: https://docs.asaas.com/reference/obter-qr-code-para-pagamento-pix
  """

  alias Bico.Payments.Asaas.Client

  @typedoc "ID da cobrança Asaas (ex.: `pay_xxx`)."
  @type id :: String.t()

  @doc """
  Cria uma cobrança PIX. Opções obrigatórias:

    * `:customer` — id do customer Asaas (vide `Bico.Payments.Asaas.Customer`)
    * `:value` — valor em reais (Decimal, float ou número)
    * `:external_reference` — UUID interno (intent id) para reconciliação
    * `:due_date` — `Date` ou string ISO `"YYYY-MM-DD"`

  Opções opcionais:

    * `:description` — texto curto exibido no app Asaas
    * `:postal_service` — `true | false` (envio físico, padrão `false`)
    * `:days_after_due_date_to_register_in_credit_bureau`, etc.
    * `:idempotency_key` — header opcional p/ retry seguro (a Asaas suporta)
    * `:split` — lista de regras `[%{walletId, fixedValue | percentualValue}]`
      quando usar subcontas; para nossa estratégia inicial não precisamos.
  """
  @spec create_pix(keyword()) :: {:ok, map()} | {:error, term()}
  def create_pix(opts) do
    customer = Keyword.fetch!(opts, :customer)
    value = Keyword.fetch!(opts, :value)
    external = Keyword.fetch!(opts, :external_reference)
    due_date = Keyword.fetch!(opts, :due_date) |> normalize_date()

    body =
      %{
        customer: customer,
        billingType: "PIX",
        value: to_amount(value),
        dueDate: due_date,
        externalReference: external,
        postalService: Keyword.get(opts, :postal_service, false)
      }
      |> maybe_put(:description, Keyword.get(opts, :description))
      |> maybe_put(:split, Keyword.get(opts, :split))

    Client.post("/payments", body, idempotency_key: Keyword.get(opts, :idempotency_key))
  end

  @doc "Recupera uma cobrança pelo `id`."
  @spec get(id()) :: {:ok, map()} | {:error, term()}
  def get(id) when is_binary(id) and id != "" do
    Client.get("/payments/" <> id)
  end

  @doc """
  Obtém o QR Code PIX (copia-e-cola + imagem base64) de uma cobrança.

  Resposta típica:
  ```
  %{
    "encodedImage" => "iVBORw0...",  # PNG base64
    "payload"      => "00020126...", # copia-e-cola
    "expirationDate" => "2026-05-23 23:59:59"
  }
  ```
  """
  @spec get_pix_qrcode(id()) :: {:ok, map()} | {:error, term()}
  def get_pix_qrcode(id) when is_binary(id) and id != "" do
    Client.get("/payments/#{id}/pixQrCode")
  end

  # ---- helpers ----

  defp to_amount(%Decimal{} = d), do: d |> Decimal.round(2) |> Decimal.to_float()
  defp to_amount(v) when is_float(v), do: Float.round(v, 2)
  defp to_amount(v) when is_integer(v), do: v * 1.0
  defp to_amount(v) when is_binary(v), do: v |> Decimal.new() |> to_amount()

  defp normalize_date(%Date{} = d), do: Date.to_iso8601(d)
  defp normalize_date(v) when is_binary(v), do: v

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
