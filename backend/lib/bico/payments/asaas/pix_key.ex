defmodule Bico.Payments.Asaas.PixKey do
  @moduledoc """
  Inferência do `type` + `value` de uma chave PIX (DICT/BACEN) — usado pela
  Asaas em `POST /transfers` (`pixAddressKey` + `pixAddressKeyType`).

  Tipos suportados: `CPF | CNPJ | EMAIL | PHONE | EVP`.
  """

  @uuid ~r/^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/

  @doc """
  A partir de uma string crua (e-mail, CPF formatado, telefone, EVP, etc.),
  devolve `{:ok, {type, value}}` ou `{:error, reason}`.

  `type` é uppercase para coincidir com o aceito pela Asaas
  (`CPF | CNPJ | EMAIL | PHONE | EVP`).
  """
  @spec infer(String.t() | nil) :: {:ok, {String.t(), String.t()}} | {:error, atom()}
  def infer(raw) when is_binary(raw) do
    t = raw |> String.trim()

    cond do
      t == "" ->
        {:error, :blank}

      String.contains?(t, "@") ->
        {:ok, {"EMAIL", String.downcase(t)}}

      Regex.match?(@uuid, t) ->
        {:ok, {"EVP", String.downcase(t)}}

      digits_only(t) |> String.length() == 14 ->
        {:ok, {"CNPJ", digits_only(t)}}

      match?({:ok, d} when byte_size(d) == 11, Bico.CPF.normalize_digits(t)) ->
        {:ok, d} = Bico.CPF.normalize_digits(t)

        cond do
          Bico.CPF.valid_digits?(d) ->
            {:ok, {"CPF", d}}

          phone_like?(t) ->
            {:ok, {"PHONE", normalize_br_phone(t)}}

          true ->
            {:ok, {"PHONE", "+55#{d}"}}
        end

      phone_like?(t) ->
        {:ok, {"PHONE", normalize_br_phone(t)}}

      String.length(t) >= 5 ->
        {:ok, {"EVP", t}}

      true ->
        {:error, :too_short}
    end
  end

  def infer(_), do: {:error, :blank}

  defp digits_only(s), do: String.replace(s, ~r/\D/, "")

  defp phone_like?(t) do
    d = digits_only(t)
    String.length(d) in [10, 11, 12, 13] and not Regex.match?(@uuid, String.trim(t))
  end

  defp normalize_br_phone(t) do
    d = digits_only(t)

    cond do
      String.starts_with?(d, "55") and String.length(d) >= 12 ->
        "+#{d}"

      String.length(d) in [10, 11] ->
        "+55#{d}"

      true ->
        "+#{d}"
    end
  end
end
