defmodule BicoWeb.ServiceAgreementController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Accounts.User
  alias Bico.ServiceAgreements

  action_fallback BicoWeb.FallbackController

  def index(conn, %{"id" => conversation_id}) do
    with %User{} = user <- current_resource(conn),
         {:ok, rows} <- ServiceAgreements.list_for_conversation(user.id, conversation_id) do
      json(conn, %{data: %{agreements: Enum.map(rows, &ServiceAgreements.public_summary/1)}})
    else
      nil ->
        unauthorized(conn)

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def create(conn, %{"id" => conversation_id} = params) do
    attrs = Map.drop(params, ["id"])

    with %User{} = user <- current_resource(conn),
         {:ok, agreement} <-
           ServiceAgreements.create_from_conversation(user, conversation_id, attrs) do
      conn
      |> put_status(:created)
      |> json(%{data: %{agreement: detail_json(agreement)}})
    else
      nil ->
        unauthorized(conn)

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, :forbidden} ->
        {:error, :forbidden}

      {:error, %Ecto.Changeset{} = cs} ->
        {:error, cs}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def show(conn, %{"id" => agreement_id}) do
    with %User{} = user <- current_resource(conn),
         {:ok, agreement} <- ServiceAgreements.fetch_for_participant(user.id, agreement_id) do
      json(conn, %{data: %{agreement: detail_json(agreement)}})
    else
      nil ->
        unauthorized(conn)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  def accept(conn, %{"id" => agreement_id}) do
    meta = connection_meta(conn)

    with %User{} = user <- current_resource(conn),
         {:ok, agreement} <- ServiceAgreements.accept(user, agreement_id, meta) do
      json(conn, %{data: %{agreement: detail_json(agreement)}})
    else
      nil ->
        unauthorized(conn)

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def cancel(conn, %{"id" => agreement_id}) do
    with %User{} = user <- current_resource(conn),
         {:ok, agreement} <- ServiceAgreements.cancel(user, agreement_id) do
      json(conn, %{data: %{agreement: detail_json(agreement)}})
    else
      nil ->
        unauthorized(conn)

      {:error, reason} ->
        {:error, reason}
    end
  end

  def confirm_complete(conn, %{"id" => agreement_id}) do
    with %User{} = user <- current_resource(conn),
         {:ok, agreement} <- ServiceAgreements.confirm_completion(user, agreement_id) do
      json(conn, %{data: %{agreement: detail_json(agreement)}})
    else
      nil ->
        unauthorized(conn)

      {:error, reason} ->
        {:error, reason}
    end
  end

  def dispute(conn, %{"id" => agreement_id} = params) do
    notes = params |> Map.get("notes", "") |> to_string() |> String.trim()

    cond do
      notes == "" ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{message: "notes_required"}})

      true ->
        with %User{} = user <- current_resource(conn),
             {:ok, agreement} <- ServiceAgreements.open_dispute(user, agreement_id, notes) do
          json(conn, %{data: %{agreement: detail_json(agreement)}})
        else
          nil ->
            unauthorized(conn)

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp detail_json(%Bico.ServiceAgreements.ServiceAgreement{} = agreement) do
    Map.merge(ServiceAgreements.public_summary(agreement), %{
      snapshot_text: agreement.snapshot_text
    })
  end

  defp connection_meta(conn) do
    %{
      ip: client_ip(conn),
      user_agent: List.first(get_req_header(conn, "user-agent"))
    }
  end

  defp client_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [h | _] ->
        h |> String.split(",") |> List.first() |> String.trim()

      _ ->
        conn.remote_ip
        |> :inet.ntoa()
        |> List.to_string()
    end
  end

  defp unauthorized(conn) do
    conn
    |> put_status(:unauthorized)
    |> json(%{error: %{message: "unauthenticated"}})
  end
end
