defmodule Bico.Repo.Migrations.CreatePlusPlatform do
  use Ecto.Migration

  def up do
    create table(:platform_settings, primary_key: false) do
      add :id, :integer, primary_key: true, default: 1
      add :free_monthly_chat_opens, :integer, null: false, default: 5
      add :plus_monthly_price_cents, :integer, null: false, default: 1990
      add :plus_annual_price_cents, :integer, null: false, default: 19900

      timestamps(type: :utc_datetime)
    end

    execute(
      "INSERT INTO platform_settings (id, free_monthly_chat_opens, plus_monthly_price_cents, plus_annual_price_cents, inserted_at, updated_at) VALUES (1, 5, 1990, 19900, NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc')"
    )

    alter table(:users) do
      add :plus_active_until, :utc_datetime
    end

    create table(:plus_payments, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :plan, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :amount_cents, :integer, null: false
      add :psp_provider, :string
      add :psp_charge_id, :string
      add :pix_copy_and_paste, :text
      add :paid_at, :utc_datetime
      add :period_start, :utc_datetime
      add :period_end, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:plus_payments, [:user_id])
    create index(:plus_payments, [:psp_charge_id])

  end

  def down do
    drop table(:plus_payments)

    alter table(:users) do
      remove :plus_active_until
    end

    drop table(:platform_settings)
  end
end
