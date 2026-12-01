defmodule Bico.Repo.Migrations.AddUserDeletesToConversations do
  use Ecto.Migration

  def change do
    alter table(:chat_conversations) do
      add :requester_deleted_at, :utc_datetime
      add :worker_deleted_at, :utc_datetime
    end
  end
end
