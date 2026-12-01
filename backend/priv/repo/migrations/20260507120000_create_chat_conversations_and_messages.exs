defmodule Bico.Repo.Migrations.CreateChatConversationsAndMessages do
  use Ecto.Migration

  def change do
    create table(:chat_conversations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :bico_id, references(:bicos, type: :binary_id, on_delete: :delete_all), null: false
      add :requester_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :worker_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :last_message_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:chat_conversations, [:requester_id])
    create index(:chat_conversations, [:worker_id])
    create unique_index(:chat_conversations, [:bico_id, :worker_id])

    create table(:chat_messages, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :conversation_id,
          references(:chat_conversations, type: :binary_id, on_delete: :delete_all),
          null: false

      add :sender_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :body, :text, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:chat_messages, [:conversation_id, :inserted_at])
  end
end
