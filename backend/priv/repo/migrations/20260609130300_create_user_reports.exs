defmodule Bico.Repo.Migrations.CreateUserReports do
  use Ecto.Migration

  def change do
    create table(:user_reports, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :reporter_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :reported_user_id,
          references(:users, type: :binary_id, on_delete: :delete_all),
          null: false

      add :conversation_id,
          references(:chat_conversations, type: :binary_id, on_delete: :nilify_all)

      add :reason, :string, null: false
      add :details, :text
      add :status, :string, null: false, default: "open"

      timestamps(type: :utc_datetime)
    end

    create index(:user_reports, [:reported_user_id])
    create index(:user_reports, [:reporter_id])
    create index(:user_reports, [:status])
  end
end
