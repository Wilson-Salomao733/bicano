defmodule BicoWeb.ModerationController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Moderation

  action_fallback BicoWeb.FallbackController

  def block(conn, %{"id" => target_id}) do
    user = current_resource(conn)

    cond do
      user == nil ->
        conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})

      user.id == target_id ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{code: "cannot_block_self", message: "Você não pode se bloquear."}})

      true ->
        case Moderation.block_user(user.id, target_id) do
          {:ok, _} ->
            json(conn, %{data: %{ok: true}})

          {:error, :cannot_block_self} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: %{code: "cannot_block_self", message: "Você não pode se bloquear."}})

          {:error, %Ecto.Changeset{} = cs} ->
            {:error, cs}
        end
    end
  end

  def unblock(conn, %{"id" => target_id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      Moderation.unblock_user(user.id, target_id)
      json(conn, %{data: %{ok: true}})
    end
  end

  def report(conn, params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      attrs = Map.take(params, ["reported_user_id", "conversation_id", "reason", "details"])

      case Moderation.create_report(user.id, attrs) do
        {:ok, _report} ->
          conn
          |> put_status(:created)
          |> json(%{data: %{ok: true}})

        {:error, %Ecto.Changeset{} = cs} ->
          {:error, cs}
      end
    end
  end
end
