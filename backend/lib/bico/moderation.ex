defmodule Bico.Moderation do
  @moduledoc """
  Bloqueio de usuários e denúncias de conteúdo/usuário (requisitos da App Store
  para conteúdo gerado por usuários — Guideline 1.2).
  """

  import Ecto.Query, warn: false
  alias Bico.Repo
  alias Bico.Moderation.{UserBlock, UserReport}

  @doc """
  Bloqueia `blocked_id` a partir de `blocker_id`. Idempotente.
  """
  def block_user(blocker_id, blocked_id)
      when is_binary(blocker_id) and is_binary(blocked_id) do
    if blocker_id == blocked_id do
      {:error, :cannot_block_self}
    else
      %UserBlock{}
      |> UserBlock.changeset(%{blocker_id: blocker_id, blocked_id: blocked_id})
      |> Repo.insert(
        on_conflict: :nothing,
        conflict_target: [:blocker_id, :blocked_id]
      )
    end
  end

  @doc """
  Desfaz o bloqueio. Sempre retorna `:ok`.
  """
  def unblock_user(blocker_id, blocked_id)
      when is_binary(blocker_id) and is_binary(blocked_id) do
    from(b in UserBlock,
      where: b.blocker_id == ^blocker_id and b.blocked_id == ^blocked_id
    )
    |> Repo.delete_all()

    :ok
  end

  @doc """
  `true` se há bloqueio em qualquer direção entre os dois usuários.
  """
  def blocked_between?(a, b) when is_binary(a) and is_binary(b) do
    Repo.exists?(
      from(x in UserBlock,
        where:
          (x.blocker_id == ^a and x.blocked_id == ^b) or
            (x.blocker_id == ^b and x.blocked_id == ^a)
      )
    )
  end

  def blocked_between?(_, _), do: false

  @doc """
  IDs de usuários que `user_id` bloqueou OU que bloquearam `user_id`.
  Útil para esconder conteúdo do feed/lista em qualquer direção.
  """
  def related_block_user_ids(user_id) when is_binary(user_id) do
    from(x in UserBlock,
      where: x.blocker_id == ^user_id or x.blocked_id == ^user_id,
      select: {x.blocker_id, x.blocked_id}
    )
    |> Repo.all()
    |> Enum.flat_map(fn {a, b} -> [a, b] end)
    |> Enum.reject(&(&1 == user_id))
    |> Enum.uniq()
  end

  def related_block_user_ids(_), do: []

  @doc """
  IDs que `user_id` bloqueou (somente direção do próprio usuário).
  """
  def blocked_ids(user_id) when is_binary(user_id) do
    from(x in UserBlock, where: x.blocker_id == ^user_id, select: x.blocked_id)
    |> Repo.all()
  end

  def blocked_ids(_), do: []

  @doc """
  Cria uma denúncia. `attrs` pode usar chaves string vindas do controller.
  """
  def create_report(reporter_id, attrs) when is_binary(reporter_id) do
    attrs =
      attrs
      |> stringify_keys()
      |> Map.put("reporter_id", reporter_id)

    %UserReport{}
    |> UserReport.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, report} = ok ->
        require Logger

        Logger.warning(
          "[moderation] new user report id=#{report.id} reporter=#{reporter_id} " <>
            "reported=#{report.reported_user_id} reason=#{report.reason}"
        )

        ok

      error ->
        error
    end
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {to_string(k), v} end)
  end

  # ----------------------------------------------------------------------------
  # Backoffice (somente admin): visualização e tratamento de denúncias.
  # ----------------------------------------------------------------------------

  @report_statuses ~w(open reviewing actioned dismissed)

  def report_statuses, do: @report_statuses

  @doc """
  Lista denúncias para o backoffice, mais recentes primeiro.
  `opts[:status]` filtra por status (ex.: "open").
  """
  def list_reports(opts \\ []) do
    status = opts[:status]

    query =
      from(r in UserReport,
        order_by: [desc: r.inserted_at],
        preload: [:reporter, :reported_user, :conversation]
      )

    query =
      if status in @report_statuses do
        from(r in query, where: r.status == ^status)
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Contagem de denúncias por status (para badges do backoffice).
  """
  def count_reports_by_status do
    from(r in UserReport, group_by: r.status, select: {r.status, count(r.id)})
    |> Repo.all()
    |> Map.new()
  end

  def get_report(id) when is_binary(id) do
    case Repo.get(UserReport, id) do
      nil -> nil
      report -> Repo.preload(report, [:reporter, :reported_user, :conversation])
    end
  end

  @doc """
  Atualiza o status de uma denúncia (open → reviewing → actioned/dismissed).
  """
  def update_report_status(%UserReport{} = report, status) when status in @report_statuses do
    report
    |> Ecto.Changeset.change(status: status)
    |> Repo.update()
  end

  def update_report_status(_report, _status), do: {:error, :invalid_status}
end
