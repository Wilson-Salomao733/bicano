defmodule BicoWeb.ReviewController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Accounts.User
  alias Bico.Reviews

  action_fallback BicoWeb.FallbackController

  def create(conn, %{"id" => agreement_id} = params) do
    attrs = Map.take(params, ["rating", "comment"])

    with %User{} = user <- current_resource(conn),
         {:ok, review} <- Reviews.create_for_agreement(user, agreement_id, attrs) do
      conn
      |> put_status(:created)
      |> json(%{data: %{review: Reviews.public_review(review)}})
    else
      nil -> unauthorized(conn)
      {:error, %Ecto.Changeset{} = cs} -> {:error, cs}
      {:error, reason} -> {:error, reason}
    end
  end

  def create_for_conversation(conn, %{"id" => conversation_id} = params) do
    attrs = Map.take(params, ["rating", "comment"])

    with %User{} = user <- current_resource(conn),
         {:ok, review} <- Reviews.create_for_conversation(user, conversation_id, attrs) do
      conn
      |> put_status(:created)
      |> json(%{data: %{review: Reviews.public_review(review)}})
    else
      nil -> unauthorized(conn)
      {:error, %Ecto.Changeset{} = cs} -> {:error, cs}
      {:error, reason} -> {:error, reason}
    end
  end

  defp unauthorized(conn) do
    conn
    |> put_status(:unauthorized)
    |> json(%{error: %{message: "unauthenticated"}})
  end
end
