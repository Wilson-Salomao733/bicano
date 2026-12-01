defmodule BicoWeb.UserController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Accounts

  action_fallback BicoWeb.FallbackController

  def show(conn, _params) do
    user = current_resource(conn)

    if user do
      case Accounts.get_user(user.id) do
        nil ->
          conn
          |> put_status(:not_found)
          |> json(%{error: %{message: "not_found"}})

        u ->
          json(conn, %{
            data: %{
              user: Accounts.user_public_json(u)
            }
          })
      end
    else
      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{message: "unauthenticated"}})
    end
  end

  def update(conn, params) do
    user = current_resource(conn)

    if user do
      case Accounts.get_user(user.id) do
        nil ->
          {:error, :not_found}

        u ->
          case Accounts.update_profile(u, params) do
            {:ok, updated} ->
              json(conn, %{data: %{user: Accounts.user_public_json(updated)}})

            {:error, %Ecto.Changeset{} = cs} ->
              {:error, cs}
          end
      end
    else
      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{message: "unauthenticated"}})
    end
  end

  def delete(conn, _params) do
    user = current_resource(conn)

    if user do
      case Accounts.get_user(user.id) do
        nil ->
          {:error, :not_found}

        u ->
          case Accounts.delete_account(u) do
            {:ok, _} ->
              json(conn, %{data: %{ok: true}})

            {:error, _} ->
              conn
              |> put_status(:unprocessable_entity)
              |> json(%{error: %{message: "account_deletion_failed"}})
          end
      end
    else
      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{message: "unauthenticated"}})
    end
  end
end
