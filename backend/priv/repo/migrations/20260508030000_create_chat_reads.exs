defmodule Bico.Repo.Migrations.CreateChatReads do
  use Ecto.Migration

  def change do
    create table(:chat_reads, primary_key: false) do
      add :conversation_id,
          references(:chat_conversations, type: :binary_id, on_delete: :delete_all),
          null: false

      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :last_read_at, :utc_datetime, null: false
    end

    create unique_index(:chat_reads, [:conversation_id, :user_id])
    create index(:chat_reads, [:user_id])
  end
end
