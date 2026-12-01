defmodule BicoWeb.Admin.AdminUserController do
  @moduledoc """
  Gestão de administradores (somente admin). Permite a um admin conceder ou
  revogar o acesso ao backoffice de outros usuários, pelo e-mail.
  """
  use BicoWeb, :controller

  alias Bico.Accounts

  action_fallback BicoWeb.FallbackController

  def index(conn, _params) do
    json(conn, %{data: %{admins: Enum.map(Accounts.list_admins(), &admin_json/1)}})
  end

  def create(conn, params) do
    email = params["email"] |> to_string() |> String.trim()

    if email == "" do
      conn
      |> put_status(:unprocessable_entity)
      |> json(%{error: %{code: "email_required", message: "Informe o e-mail."}})
    else
      case Accounts.set_admin_by_email(email, true) do
        {:ok, user} ->
          conn |> put_status(:created) |> json(%{data: %{admin: admin_json(user)}})

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{error: %{code: "user_not_found", message: "Usuário não encontrado."}})

        {:error, %Ecto.Changeset{} = cs} ->
          {:error, cs}
      end
    end
  end

  def delete(conn, %{"id" => id}) do
    case Accounts.revoke_admin(id) do
      {:ok, _user} ->
        json(conn, %{data: %{ok: true}})

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, %Ecto.Changeset{} = cs} ->
        {:error, cs}
    end
  end

  defp admin_json(user) do
    %{id: user.id, name: user.name, email: user.email, avatar_url: user.avatar_url}
  end
end
