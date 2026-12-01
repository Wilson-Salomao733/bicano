defmodule Bico.Features do
  @moduledoc """
  Flags de produto. Contratos formais (acordos + PIX de serviço) podem ser
  reativados no futuro sem remover o código.
  """

  def service_contracts_enabled? do
    Application.get_env(:bico, :service_contracts_enabled, false)
  end

  def ensure_service_contracts_enabled do
    if service_contracts_enabled?(), do: :ok, else: {:error, :service_contracts_disabled}
  end
end
