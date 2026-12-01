defmodule BicoWeb.Admin.ReportController do
  @moduledoc """
  Backoffice de moderação (somente admin). Lista e trata denúncias de usuários.
  """
  use BicoWeb, :controller

  alias Bico.Accounts
  alias Bico.Moderation

  action_fallback BicoWeb.FallbackController

  def index(conn, params) do
    reports = Moderation.list_reports(status: params["status"])

    json(conn, %{
      data: %{
        counts: Moderation.count_reports_by_status(),
        reports: Enum.map(reports, &report_json/1)
      }
    })
  end

  def update(conn, %{"id" => id} = params) do
    case Moderation.get_report(id) do
      nil ->
        {:error, :not_found}

      report ->
        case Moderation.update_report_status(report, params["status"]) do
          {:ok, updated} ->
            json(conn, %{data: %{report: report_json(Moderation.get_report(updated.id))}})

          {:error, :invalid_status} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: %{code: "invalid_status", message: "invalid_status"}})

          {:error, %Ecto.Changeset{} = cs} ->
            {:error, cs}
        end
    end
  end

  @doc """
  Ação de moderação: remove (anonimiza + soft delete) o usuário denunciado e
  marca a denúncia como tratada.
  """
  def remove_reported_user(conn, %{"id" => id}) do
    case Moderation.get_report(id) do
      nil ->
        {:error, :not_found}

      %{reported_user: nil} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{code: "user_unavailable", message: "user_unavailable"}})

      report ->
        with {:ok, _} <- Accounts.delete_account(report.reported_user),
             {:ok, _} <- Moderation.update_report_status(report, "actioned") do
          json(conn, %{data: %{report: report_json(Moderation.get_report(report.id))}})
        else
          {:error, _} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: %{code: "action_failed", message: "action_failed"}})
        end
    end
  end

  defp report_json(report) do
    %{
      id: report.id,
      reason: report.reason,
      details: report.details,
      status: report.status,
      inserted_at: report.inserted_at,
      reporter: user_brief(report.reporter),
      reported_user: user_brief(report.reported_user),
      conversation_id: report.conversation_id
    }
  end

  defp user_brief(nil), do: nil

  defp user_brief(user) do
    %{
      id: user.id,
      name: user.name,
      email: user.email,
      avatar_url: user.avatar_url,
      deleted: not is_nil(user.deleted_at)
    }
  end
end
