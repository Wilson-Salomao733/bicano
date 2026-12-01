defmodule Bico.Repo.Migrations.DailyAccessAndBicoFeatures do
  use Ecto.Migration

  def up do
    rename table(:subscription_plans), :monthly_chat_opens_limit, to: :daily_bico_access_limit

    execute("""
    UPDATE subscription_plans SET
      daily_bico_access_limit = CASE key
        WHEN 'free' THEN 2
        WHEN 'biquinho' THEN 5
        WHEN 'bicudo' THEN 10
        WHEN 'bicao' THEN NULL
        ELSE daily_bico_access_limit
      END,
      updated_at = NOW() AT TIME ZONE 'utc'
    """)

    alter table(:bicos) do
      add :featured_until, :utc_datetime
      add :applications_closed_at, :utc_datetime
      add :applications_closed_by_id, references(:users, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:bicos, [:featured_until])
    create index(:bicos, [:applications_closed_at])

    create table(:worker_pin_reservations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :worker_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :bico_id, references(:bicos, type: :binary_id, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:worker_pin_reservations, [:bico_id])
    create index(:worker_pin_reservations, [:worker_id])
  end

  def down do
    drop table(:worker_pin_reservations)

    alter table(:bicos) do
      remove :applications_closed_by_id
      remove :applications_closed_at
      remove :featured_until
    end

    rename table(:subscription_plans), :daily_bico_access_limit, to: :monthly_chat_opens_limit
  end
end
