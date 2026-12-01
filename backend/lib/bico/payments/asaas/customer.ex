defmodule Bico.Payments.Asaas.Customer do
  @moduledoc """
  Gestão de **customers** (clientes) na Asaas — `POST /customers` e `GET /customers`.

  A Asaas exige um customer existente antes de criar a cobrança PIX. Reutilizamos
  pelo CPF/CNPJ: se já existir, devolvemos o `id`; senão criamos.

  Docs: https://docs.asaas.com/reference/criar-novo-cliente
  """

  alias Bico.Accounts.User
  alias Bico.CPF
  alias Bico.Payments.Asaas.Client

  @typedoc "ID do customer na Asaas (`cus_xxx`)."
  @type id :: String.t()

  @doc """
  Garante que existe um customer Asaas para o `hirer` (User). Devolve `{:ok, id}`.

  Estratégia:
    1. Tenta `GET /customers?cpfCnpj=<digits>` (lookup por CPF/CNPJ).
    2. Se não existir, cria via `POST /customers` usando nome + e-mail + CPF.

  Retorna `{:error, :hirer_cpf_required}` se o usuário não tiver CPF válido
  (PIX na Asaas exige CPF/CNPJ do pagador).
  """
  @spec ensure_for_hirer(User.t() | nil) :: {:ok, id()} | {:error, term()}
  def ensure_for_hirer(nil), do: {:error, :hirer_missing}

  def ensure_for_hirer(%User{} = hirer) do
    with {:ok, cpf} <- normalize_cpf(hirer.cpf),
         {:ok, existing} <- find_by_cpf_cnpj(cpf) do
      case existing do
        nil -> create(%{name: display_name(hirer), email: email_or_nil(hirer), cpf_cnpj: cpf})
        id when is_binary(id) -> {:ok, id}
      end
    end
  end

  @doc """
  Procura customer existente por CPF/CNPJ. Retorna `{:ok, nil}` quando não há,
  ou `{:ok, "cus_..."}`.
  """
  @spec find_by_cpf_cnpj(String.t()) :: {:ok, nil | id()} | {:error, term()}
  def find_by_cpf_cnpj(cpf_cnpj) when is_binary(cpf_cnpj) do
    case Client.get("/customers", params: [cpfCnpj: cpf_cnpj, limit: 1]) do
      {:ok, %{"data" => [%{"id" => id} | _]}} -> {:ok, id}
      {:ok, %{"data" => _}} -> {:ok, nil}
      {:ok, _} -> {:ok, nil}
      {:error, _} = err -> err
    end
  end

  @doc """
  Cria um customer novo.

  Campos obrigatórios pela Asaas:
    * `:name` — nome do cliente
    * `:cpf_cnpj` — somente dígitos

  Opcionais:
    * `:email` — e-mail (recebe avisos automáticos do Asaas)
    * `:phone`, `:mobile_phone`, `:postal_code`, `:address`, etc.
  """
  @spec create(map()) :: {:ok, id()} | {:error, term()}
  def create(%{name: name, cpf_cnpj: cpf_cnpj} = attrs)
      when is_binary(name) and is_binary(cpf_cnpj) do
    body =
      %{
        name: name,
        cpfCnpj: cpf_cnpj,
        notificationDisabled: true
      }
      |> maybe_put(:email, Map.get(attrs, :email))
      |> maybe_put(:phone, Map.get(attrs, :phone))
      |> maybe_put(:mobilePhone, Map.get(attrs, :mobile_phone))

    case Client.post("/customers", body) do
      {:ok, %{"id" => id}} -> {:ok, id}
      {:ok, body} -> {:error, {:asaas_customer_unexpected_response, body}}
      {:error, _} = err -> err
    end
  end

  # ---- privados ----

  defp normalize_cpf(value) do
    case CPF.normalize_digits(value) do
      {:ok, d} when byte_size(d) == 11 ->
        if CPF.valid_digits?(d), do: {:ok, d}, else: {:error, :hirer_cpf_invalid}

      _ ->
        {:error, :hirer_cpf_required}
    end
  end

  defp email_or_nil(%User{email: email}) when is_binary(email) do
    case String.trim(email) do
      "" -> nil
      v -> v
    end
  end

  defp email_or_nil(_), do: nil

  defp display_name(%User{name: name}) when is_binary(name) do
    case String.trim(name) do
      "" -> "Cliente Bicano"
      n -> n
    end
  end

  defp display_name(_), do: "Cliente Bicano"

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
