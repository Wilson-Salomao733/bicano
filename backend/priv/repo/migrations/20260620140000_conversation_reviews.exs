defmodule Bico.Repo.Migrations.ConversationReviews do
  use Ecto.Migration

  def up do
    alter table(:service_reviews) do
      add :conversation_id,
          references(:chat_conversations, type: :binary_id, on_delete: :delete_all)
    end

    execute("ALTER TABLE service_reviews ALTER COLUMN service_agreement_id DROP NOT NULL")

    create index(:service_reviews, [:conversation_id])
    create unique_index(:service_reviews, [:conversation_id, :reviewer_id])
  end

  def down do
    drop unique_index(:service_reviews, [:conversation_id, :reviewer_id])
    drop index(:service_reviews, [:conversation_id])

    alter table(:service_reviews) do
      remove :conversation_id
    end

    execute("ALTER TABLE service_reviews ALTER COLUMN service_agreement_id SET NOT NULL")
  end
end
