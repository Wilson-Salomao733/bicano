defmodule Bico.Payments.Asaas.Transfer do
  @moduledoc """
  Transferências PIX da conta Asaas da plataforma para uma **chave PIX externa**
  (do prestador) — `POST /transfers`.

  A Asaas aceita transferir para qualquer chave PIX nacional sem onboarding
  do destinatário e sem assinatura RSA.

  Docs: https://docs.asaas.com/reference/criar-uma-transferencia
  """

  alias Bico.Payments.Asaas.Client

  @typedoc "Tipo de chave PIX aceita pela Asaas (uppercase)."
  @type pix_key_type :: String.t()

  @doc """
  Inicia uma transferência PIX. Opções obrigatórias:

    * `:value` — valor em reais (Decimal, float ou número)
    * `:pix_address_key` — chave PIX do destinatário (CPF/CNPJ/email/celular/aleatória)
    * `:pix_address_key_type` — `"CPF" | "CNPJ" | "EMAIL" | "PHONE" | "EVP"`

  Opcionais:

    * `:description` — descrição
    * `:idempotency_key` — header de idempotência (recomendado)
    * `:external_reference` — id interno (intent.id)
    * `:scheduled_date` — `Date` ou ISO string `"YYYY-MM-DD"`

  Resposta inclui `id`, `status` (`PENDING | BANK_PROCESSING | DONE | FAILED`),
  `value`, taxas, `dateCreated`, etc.
  """
  @spec create_pix(keyword()) :: {:ok, map()} | {:error, term()}
  def create_pix(opts) do
    value = Keyword.fetch!(opts, :value)
    key = Keyword.fetch!(opts, :pix_address_key)
    key_type = Keyword.fetch!(opts, :pix_address_key_type) |> String.upcase()

    body =
      %{
        operationType: "PIX",
        value: to_amount(value),
        pixAddressKey: key,
        pixAddressKeyType: key_type
      }
      |> maybe_put(:description, Keyword.get(opts, :description))
      |> maybe_put(:externalReference, Keyword.get(opts, :external_reference))
      |> maybe_put(:scheduledDate, Keyword.get(opts, :scheduled_date) |> normalize_date())

    Client.post("/transfers", body, idempotency_key: Keyword.get(opts, :idempotency_key))
  end

  @doc "Consulta uma transferência pelo id."
  @spec get(String.t()) :: {:ok, map()} | {:error, term()}
  def get(id) when is_binary(id) and id != "" do
    Client.get("/transfers/" <> id)
  end

  # ---- helpers ----

  defp to_amount(%Decimal{} = d), do: d |> Decimal.round(2) |> Decimal.to_float()
  defp to_amount(v) when is_float(v), do: Float.round(v, 2)
  defp to_amount(v) when is_integer(v), do: v * 1.0
  defp to_amount(v) when is_binary(v), do: v |> Decimal.new() |> to_amount()

  defp normalize_date(nil), do: nil
  defp normalize_date(%Date{} = d), do: Date.to_iso8601(d)
  defp normalize_date(v) when is_binary(v), do: v

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
