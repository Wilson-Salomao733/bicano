defmodule Bico.Chats.Conversation do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "chat_conversations" do
    field :last_message_at, :utc_datetime
    field :requester_deleted_at, :utc_datetime
    field :worker_deleted_at, :utc_datetime

    belongs_to :bico, Bico.Jobs.BicoJob
    belongs_to :requester, Bico.Accounts.User
    belongs_to :worker, Bico.Accounts.User

    has_many :messages, Bico.Chats.Message

    timestamps(type: :utc_datetime)
  end

  def create_changeset(conv, attrs) do
    conv
    |> cast(attrs, [:bico_id, :requester_id, :worker_id, :last_message_at])
    |> validate_required([:bico_id, :requester_id, :worker_id])
    |> foreign_key_constraint(:bico_id)
    |> foreign_key_constraint(:requester_id)
    |> foreign_key_constraint(:worker_id)
    |> unique_constraint([:bico_id, :worker_id],
      name: :chat_conversations_bico_id_worker_id_index
    )
  end

  def touch_changeset(conv, at) do
    # Nova atividade reexibe a conversa para ambos (desfaz exclusão por usuário).
    change(conv, last_message_at: at, requester_deleted_at: nil, worker_deleted_at: nil)
  end

  def delete_for_changeset(conv, :requester, at), do: change(conv, requester_deleted_at: at)
  def delete_for_changeset(conv, :worker, at), do: change(conv, worker_deleted_at: at)
end
