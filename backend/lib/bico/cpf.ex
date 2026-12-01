defmodule Bico.CPF do
  @moduledoc """
  Normalização algorítmica de CPF brasileiro (dígitos verificadores). Não equivale à situação fiscal na Receita.
  """

  @blocked_sequences MapSet.new([
                       "00000000000",
                       "11111111111",
                       "22222222222",
                       "33333333333",
                       "44444444444",
                       "55555555555",
                       "66666666666",
                       "77777777777",
                       "88888888888",
                       "99999999999"
                     ])

  @doc """
  Extrai apenas os 11 dígitos ou `:error`.
  """
  def normalize_digits(input) when is_binary(input) do
    digits = String.replace(input, ~r/\D/, "")

    if byte_size(digits) == 11, do: {:ok, digits}, else: :error
  end

  def normalize_digits(_), do: :error

  @spec valid_digits?(binary()) :: boolean()
  def valid_digits?(<<_::binary-size(11)>> = d) do
    if MapSet.member?(@blocked_sequences, d) do
      false
    else
      ints = for <<c <- d>>, do: c - ?0

      verifier(Enum.take(ints, 9), 10) == Enum.at(ints, 9) &&
        verifier(Enum.take(ints, 10), 11) == Enum.at(ints, 10)
    end
  end

  def valid_digits?(_), do: false

  @doc """
  Máscara de exibição (API). Não exponha dígitos completos em texto claro ao cliente sem necessidade.
  """
  def masked_display_digits(digits) when is_binary(digits) and byte_size(digits) == 11 do
    "***.***.***-#{binary_part(digits, 9, 2)}"
  end

  def masked_display_digits(_), do: "***"

  defp verifier(digits, start_weight) do
    sum =
      digits
      |> Enum.with_index(fn dig, idx -> dig * (start_weight - idx) end)
      |> Enum.reduce(0, &+/2)

    rem_digit = rem(sum, 11)
    if rem_digit < 2, do: 0, else: 11 - rem_digit
  end
end
