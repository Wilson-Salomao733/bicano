defmodule Bico.Repo.Migrations.CreateUsersAndBicos do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :email, :string, null: false
      add :name, :string, null: false
      add :password_hash, :string
      add :google_sub, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])
    create unique_index(:users, [:google_sub], where: "google_sub IS NOT NULL")

    create table(:bicos, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :title, :string, null: false
      add :description, :text, null: false
      add :latitude, :float, null: false
      add :longitude, :float, null: false
      add :address_text, :string
      add :pay_estimate, :decimal, precision: 12, scale: 2

      add :status, :string,
        null: false,
        default: "open"

      add :user_id,
          references(:users, type: :binary_id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:bicos, [:status])
    create index(:bicos, [:latitude, :longitude])
  end
end
