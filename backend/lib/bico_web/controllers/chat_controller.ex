defmodule BicoWeb.ChatController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Chats
  alias Bico.Reviews

  action_fallback BicoWeb.FallbackController

  def index(conn, _params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      rows = Chats.list_for_user(user.id)

      json(conn, %{data: %{conversations: Enum.map(rows, &conversation_json(&1, user.id))}})
    end
  end

  def create(conn, %{"worker_id" => worker_id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Chats.open_direct_from_hirer(user, worker_id) do
        {:ok, conv} ->
          conn
          |> put_status(:created)
          |> json(%{
            data: %{
              conversation: conversation_json(%{conversation: conv, last_message: nil}, user.id)
            }
          })

        {:error, :forbidden} ->
          {:error, :forbidden}

        {:error, :blocked} ->
          {:error, :blocked}

        {:error, :subscription_people_search_forbidden} ->
          {:error, :subscription_people_search_forbidden}

        {:error, :not_found} ->
          {:error, :not_found}

        {:error, %Ecto.Changeset{} = cs} ->
          {:error, cs}
      end
    end
  end

  def create(conn, params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      bico_id = params["bico_id"]
      lock_pin = params["lock_pin"] in [true, "true", "1", 1]

      case Chats.open_for_job(bico_id, user, lock_pin: lock_pin) do
        {:ok, conv} ->
          conn
          |> put_status(:created)
          |> json(%{
            data: %{
              conversation: conversation_json(%{conversation: conv, last_message: nil}, user.id)
            }
          })

        {:error, :forbidden} ->
          {:error, :forbidden}

        {:error, :blocked} ->
          {:error, :blocked}

        {:error, :plus_chat_limit_reached} ->
          {:error, :plus_chat_limit_reached}

        {:error, :subscription_chat_limit_reached} ->
          {:error, :subscription_chat_limit_reached}

        {:error, :bico_applications_closed} ->
          {:error, :bico_applications_closed}

        {:error, :pin_reservation_limit_reached} ->
          {:error, :pin_reservation_limit_reached}

        {:error, :not_found} ->
          {:error, :not_found}

        {:error, %Ecto.Changeset{} = cs} ->
          {:error, cs}
      end
    end
  end

  def messages(conn, %{"id" => conversation_id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Chats.list_messages(conversation_id, user.id) do
        {:ok, %{conversation: conv, messages: msgs}} ->
          json(conn, %{
            data: %{
              conversation:
                conversation_json(%{conversation: conv, last_message: List.last(msgs)}, user.id),
              messages: Enum.map(msgs, &message_json(&1, user.id))
            }
          })

        {:error, :not_found} ->
          {:error, :not_found}
      end
    end
  end

  def send_message(conn, %{"id" => conversation_id, "body" => body}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Chats.send_message(conversation_id, user, body) do
        {:ok, msg} ->
          conn
          |> put_status(:created)
          |> json(%{data: %{message: message_json(msg, user.id)}})

        {:error, :validation_failed} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: %{message: "validation_failed"}})

        {:error, :blocked} ->
          {:error, :blocked}

        {:error, :not_found} ->
          {:error, :not_found}
      end
    end
  end

  def send_message(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "body_required"}})
  end

  def notifications(conn, _params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      items = Chats.list_notifications(user.id)

      json(conn, %{
        data: %{
          unread_count: length(items),
          notifications: Enum.map(items, &notification_json/1)
        }
      })
    end
  end

  def delete(conn, %{"id" => conversation_id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Chats.delete_for_user(conversation_id, user) do
        {:ok, _} ->
          json(conn, %{data: %{ok: true}})

        {:error, :not_found} ->
          {:error, :not_found}

        {:error, _} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: %{message: "delete_conversation_failed"}})
      end
    end
  end

  def mark_read(conn, %{"id" => conversation_id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Chats.mark_conversation_read(conversation_id, user) do
        {:ok, _} ->
          json(conn, %{data: %{ok: true}})

        {:error, :not_found} ->
          conn |> put_status(:not_found) |> json(%{error: %{message: "not_found"}})

        {:error, _} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: %{message: "mark_read_failed"}})
      end
    end
  end

  alias Bico.Reviews
  alias Bico.Subscriptions

  defp conversation_json(%{conversation: conv, last_message: last}, user_id) do
    counterpart = if conv.requester_id == user_id, do: conv.worker, else: conv.requester
    review_summary = Reviews.public_summary_for_user(counterpart.id)
    tier = Subscriptions.effective_tier(counterpart)

    %{
      id: conv.id,
      bico: %{
        id: conv.bico.id,
        title: conv.bico.title,
        status: conv.bico.status,
        accepting_applications: Bico.Jobs.accepting_applications?(conv.bico)
      },
      counterpart: %{
        id: counterpart.id,
        name: counterpart.name,
        email: counterpart.email,
        avatar_url: counterpart.avatar_url,
        bio: counterpart.bio,
        tier: tier,
        tier_name: Subscriptions.get_plan!(tier).name,
        rating_average: review_summary.average,
        rating_count: review_summary.count,
        recent_reviews: review_summary.recent_reviews
      },
      requester_id: conv.requester_id,
      worker_id: conv.worker_id,
      my_review: Reviews.my_conversation_review_json(user_id, conv.id),
      inserted_at: conv.inserted_at,
      last_message:
        if(last,
          do: %{
            id: last.id,
            body: last.body,
            sender_id: last.sender_id,
            inserted_at: last.inserted_at
          },
          else: nil
        )
    }
  end

  defp message_json(msg, user_id) do
    %{
      id: msg.id,
      body: msg.body,
      sender_id: msg.sender_id,
      from_me: msg.sender_id == user_id,
      inserted_at: msg.inserted_at
    }
  end

  defp notification_json(item) do
    %{
      conversation_id: item.conversation_id,
      counterpart_id: item.counterpart_id,
      counterpart_name: item.counterpart_name,
      message_preview: item.message_preview,
      inserted_at: item.inserted_at
    }
  end
end
