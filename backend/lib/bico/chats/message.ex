defmodule Bico.Chats.Message do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "chat_messages" do
    field :body, :string

    belongs_to :conversation, Bico.Chats.Conversation
    belongs_to :sender, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def create_changeset(msg, attrs) do
    msg
    |> cast(attrs, [:conversation_id, :sender_id, :body])
    |> validate_required([:conversation_id, :sender_id, :body])
    |> validate_length(:body, min: 1, max: 4000)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:sender_id)
  end
end
