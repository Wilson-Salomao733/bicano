defmodule Bico.Chats.ChatRead do
  @moduledoc false

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false

  @foreign_key_type :binary_id

  schema "chat_reads" do
    belongs_to :conversation, Bico.Chats.Conversation,
      foreign_key: :conversation_id,
      type: :binary_id

    belongs_to :user, Bico.Accounts.User, foreign_key: :user_id, type: :binary_id

    field :last_read_at, :utc_datetime
  end

  def changeset(read, attrs) do
    read
    |> cast(attrs, [:conversation_id, :user_id, :last_read_at])
    |> validate_required([:conversation_id, :user_id, :last_read_at])
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:user_id)
    |> unique_constraint([:conversation_id, :user_id])
  end
end
