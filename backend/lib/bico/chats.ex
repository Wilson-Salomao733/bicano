defmodule Bico.Chats do
  @moduledoc false

  import Ecto.Query, warn: false
  alias Bico.Repo
  alias Bico.Chats.{Conversation, Message}
  alias Bico.Chats.ChatRead
  alias Bico.Jobs
  alias Bico.Moderation

  def list_for_user(user_id) do
    blocked = Moderation.related_block_user_ids(user_id)

    convs =
      from(c in Conversation,
        where:
          (c.requester_id == ^user_id and is_nil(c.requester_deleted_at)) or
            (c.worker_id == ^user_id and is_nil(c.worker_deleted_at)),
        order_by: [desc: c.last_message_at, desc: c.inserted_at],
        preload: [:bico, :requester, :worker]
      )
      |> Repo.all()
      |> Enum.reject(fn c ->
        counterpart_id = if c.requester_id == user_id, do: c.worker_id, else: c.requester_id
        counterpart_id in blocked
      end)

    Enum.map(convs, fn c ->
      latest =
        from(m in Message,
          where: m.conversation_id == ^c.id,
          order_by: [desc: m.inserted_at],
          limit: 1,
          preload: [:sender]
        )
        |> Repo.one()

      %{conversation: c, last_message: latest}
    end)
  end

  @doc """
  Exclui a conversa apenas para o usuário atual (soft delete por participante).
  A conversa some da lista dele; reaparece se houver nova mensagem.
  """
  def delete_for_user(conversation_id, %Bico.Accounts.User{} = user) do
    with {:ok, conv} <- fetch_participant_conversation(conversation_id, user.id) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      side = if conv.requester_id == user.id, do: :requester, else: :worker

      conv
      |> Conversation.delete_for_changeset(side, now)
      |> Repo.update()
    end
  end

  def open_for_job(job_id, %Bico.Accounts.User{} = worker, opts \\ []) do
    lock_pin = Keyword.get(opts, :lock_pin, false)

    case Jobs.get_job(job_id) do
      nil ->
        {:error, :not_found}

      job ->
        cond do
          job.user_id in [nil, ""] ->
            {:error, :forbidden}

          job.user_id == worker.id ->
            {:error, :forbidden}

          not Jobs.accepting_applications?(job) ->
            {:error, :bico_applications_closed}

          Moderation.blocked_between?(job.user_id, worker.id) ->
            {:error, :blocked}

          true ->
            with :ok <- Bico.Subscriptions.assert_can_open_new_chat(worker, job_id),
                 {:ok, conv} <- upsert_conversation(job, worker.id),
                 :ok <- maybe_lock_pin(job, worker, lock_pin) do
              {:ok, conv}
            end
        end
    end
  end

  defp maybe_lock_pin(job, worker, true) do
    case Jobs.reserve_pin(job, worker) do
      {:ok, _} -> :ok
      {:error, :bico_applications_closed} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp maybe_lock_pin(_job, _worker, _), do: :ok

  @doc """
  Contratante (Bicão) inicia chat direto com um profissional.
  """
  def open_direct_from_hirer(%Bico.Accounts.User{} = hirer, worker_id)
      when is_binary(worker_id) do
    with :ok <- Bico.Subscriptions.assert_can_search_people(hirer),
         %Bico.Accounts.User{} = worker <- Bico.Accounts.get_user(worker_id),
         false <- worker.id == hirer.id,
         false <- Moderation.blocked_between?(hirer.id, worker.id) do
      case find_direct_conversation(hirer.id, worker.id) do
        %Conversation{} = conv ->
          {:ok, conv |> Repo.preload([:bico, :requester, :worker])}

        nil ->
          with {:ok, job} <- ensure_direct_bico(hirer, worker) do
            upsert_direct_conversation(job, hirer.id, worker.id)
          end
      end
    else
      nil -> {:error, :not_found}
      true -> {:error, :forbidden}
      {:error, _} = err -> err
    end
  end

  def open_direct_from_hirer(_, _), do: {:error, :validation_failed}

  def list_messages(conversation_id, user_id) do
    with {:ok, conv} <- fetch_participant_conversation(conversation_id, user_id) do
      messages =
        from(m in Message,
          where: m.conversation_id == ^conv.id,
          order_by: [asc: m.inserted_at],
          preload: [:sender]
        )
        |> Repo.all()

      {:ok, %{conversation: conv, messages: messages}}
    end
  end

  def list_notifications(user_id) do
    conv_rows = list_for_user(user_id)
    conversation_ids = Enum.map(conv_rows, & &1.conversation.id)

    reads =
      if conversation_ids == [] do
        %{}
      else
        from(r in ChatRead,
          where: r.user_id == ^user_id and r.conversation_id in ^conversation_ids,
          select: {r.conversation_id, r.last_read_at}
        )
        |> Repo.all()
        |> Map.new()
      end

    conv_rows
    |> Enum.filter(fn %{conversation: conv, last_message: last} ->
      last != nil and
        last.sender_id != user_id and
        case Map.get(reads, conv.id) do
          nil -> true
          last_read_at -> DateTime.compare(last.inserted_at, last_read_at) == :gt
        end
    end)
    |> Enum.map(fn %{conversation: conv, last_message: last} ->
      counterpart = if conv.requester_id == user_id, do: conv.worker, else: conv.requester

      %{
        conversation_id: conv.id,
        counterpart_name: counterpart.name || counterpart.email || "Contato",
        counterpart_id: counterpart.id,
        message_preview: String.slice(last.body || "", 0, 120),
        inserted_at: last.inserted_at
      }
    end)
  end

  def mark_conversation_read(conversation_id, %Bico.Accounts.User{} = user) do
    with {:ok, _conv} <- fetch_participant_conversation(conversation_id, user.id) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      %ChatRead{}
      |> ChatRead.changeset(%{
        conversation_id: conversation_id,
        user_id: user.id,
        last_read_at: now
      })
      |> Repo.insert(
        on_conflict: [set: [last_read_at: now]],
        conflict_target: [:conversation_id, :user_id]
      )
      |> case do
        {:ok, _} -> {:ok, :marked}
        error -> error
      end
    end
  end

  def send_message(conversation_id, %Bico.Accounts.User{} = sender, body) when is_binary(body) do
    text = String.trim(body)

    cond do
      text == "" ->
        {:error, :validation_failed}

      true ->
        with {:ok, conv} <- fetch_participant_conversation(conversation_id, sender.id),
             :ok <- validate_not_blocked(conv, sender.id),
             {:ok, msg} <- create_message(conv.id, sender.id, text),
             {:ok, _} <- touch_conversation(conv) do
          {:ok, msg}
        end
    end
  end

  def send_message(_, _, _), do: {:error, :validation_failed}

  defp upsert_conversation(job, worker_id) do
    case Repo.get_by(Conversation, bico_id: job.id, worker_id: worker_id) do
      nil ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        %Conversation{}
        |> Conversation.create_changeset(%{
          bico_id: job.id,
          requester_id: job.user_id,
          worker_id: worker_id,
          last_message_at: now
        })
        |> Repo.insert()
        |> case do
          {:ok, created} -> {:ok, Repo.preload(created, [:bico, :requester, :worker])}
          error -> error
        end

      conv ->
        {:ok, conv |> Repo.preload([:bico, :requester, :worker])}
    end
  end

  defp upsert_direct_conversation(job, hirer_id, worker_id) do
    case Repo.get_by(Conversation, bico_id: job.id, requester_id: hirer_id, worker_id: worker_id) do
      nil ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        %Conversation{}
        |> Conversation.create_changeset(%{
          bico_id: job.id,
          requester_id: hirer_id,
          worker_id: worker_id,
          last_message_at: now
        })
        |> Repo.insert()
        |> case do
          {:ok, created} -> {:ok, Repo.preload(created, [:bico, :requester, :worker])}
          error -> error
        end

      conv ->
        {:ok, conv |> Repo.preload([:bico, :requester, :worker])}
    end
  end

  defp find_direct_conversation(hirer_id, worker_id) do
    from(c in Conversation,
      where: c.requester_id == ^hirer_id and c.worker_id == ^worker_id,
      order_by: [desc: c.inserted_at],
      limit: 1
    )
    |> Repo.one()
  end

  defp ensure_direct_bico(hirer, worker) do
    {lat, lng} = hirer_default_coords(hirer.id)
    worker_label = worker.name || "profissional"

    Jobs.create_job(hirer, %{
      "title" => "Contato direto — #{worker_label}",
      "description" =>
        "Conversa iniciada pela busca de profissionais. Combine o serviço pelo chat.",
      "latitude" => lat,
      "longitude" => lng,
      "status" => "open"
    })
  end

  defp hirer_default_coords(hirer_id) do
    case Repo.one(
           from b in Bico.Jobs.BicoJob,
             where: b.user_id == ^hirer_id,
             order_by: [desc: b.inserted_at],
             limit: 1,
             select: {b.latitude, b.longitude}
         ) do
      {lat, lng} when is_number(lat) and is_number(lng) -> {lat, lng}
      _ -> {-23.561414, -46.655881}
    end
  end

  @doc false
  def fetch_participant_conversation(conversation_id, user_id) do
    query =
      from(c in Conversation,
        where: c.id == ^conversation_id,
        where: c.requester_id == ^user_id or c.worker_id == ^user_id,
        preload: [:bico, :requester, :worker]
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      conv -> {:ok, conv}
    end
  end

  defp create_message(conversation_id, sender_id, text) do
    %Message{}
    |> Message.create_changeset(%{
      conversation_id: conversation_id,
      sender_id: sender_id,
      body: text
    })
    |> Repo.insert()
  end

  defp validate_not_blocked(%Conversation{} = conv, sender_id) do
    counterpart_id =
      if conv.requester_id == sender_id, do: conv.worker_id, else: conv.requester_id

    if Moderation.blocked_between?(sender_id, counterpart_id) do
      {:error, :blocked}
    else
      :ok
    end
  end

  defp touch_conversation(conv) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    conv
    |> Conversation.touch_changeset(now)
    |> Repo.update()
  end
end
