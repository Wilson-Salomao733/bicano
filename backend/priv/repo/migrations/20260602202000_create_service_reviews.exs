defmodule Bico.Repo.Migrations.CreateServiceReviews do
  use Ecto.Migration

  def change do
    create table(:service_reviews, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :service_agreement_id,
          references(:service_agreements, type: :binary_id, on_delete: :delete_all),
          null: false

      add :reviewer_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :reviewee_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :rating, :integer, null: false
      add :comment, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:service_reviews, [:service_agreement_id, :reviewer_id])
    create index(:service_reviews, [:reviewee_id])
    create index(:service_reviews, [:reviewer_id])

    create constraint(:service_reviews, :rating_between_1_and_5,
             check: "rating >= 1 and rating <= 5"
           )

    create constraint(:service_reviews, :reviewer_cannot_review_self,
             check: "reviewer_id <> reviewee_id"
           )
  end
end
