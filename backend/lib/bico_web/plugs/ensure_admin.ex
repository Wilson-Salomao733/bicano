defmodule BicoWeb.Plugs.EnsureAdmin do
  @moduledoc """
  Garante que o usuário autenticado é administrador (acesso ao backoffice).

  Deve rodar depois da `AuthPipeline` (que carrega o `current_resource`).
  Quem não for admin recebe 403 e a conexão é interrompida.
  """

  import Plug.Conn
  import Guardian.Plug, only: [current_resource: 1]

  def init(opts), do: opts

  def call(conn, _opts) do
    case current_resource(conn) do
      %{is_admin: true} ->
        conn

      _ ->
        conn
        |> put_status(:forbidden)
        |> Phoenix.Controller.json(%{error: %{code: "forbidden", message: "admin_only"}})
        |> halt()
    end
  end
end
