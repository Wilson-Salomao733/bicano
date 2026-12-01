defmodule Bico.Repo.Migrations.SubscriptionPlans do
  use Ecto.Migration

  def up do
    create table(:subscription_plans, primary_key: false) do
      add :key, :string, primary_key: true
      add :name, :string, null: false
      add :metal_label, :string
      add :sort_order, :integer, null: false, default: 0
      add :monthly_price_cents, :integer, null: false, default: 0
      add :annual_price_cents, :integer, null: false, default: 0
      add :monthly_chat_opens_limit, :integer
      add :search_radius_km, :integer
      add :can_search_people, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    execute("""
    INSERT INTO subscription_plans
      (key, name, metal_label, sort_order, monthly_price_cents, annual_price_cents,
       monthly_chat_opens_limit, search_radius_km, can_search_people, inserted_at, updated_at)
    VALUES
      ('free', 'Grátis', NULL, 0, 0, 0, 5, 10, false, NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc'),
      ('biquinho', 'Biquinho', 'Bronze', 1, 990, 9900, 15, 25, false, NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc'),
      ('bicudo', 'Bicudo', 'Prata', 2, 1990, 19900, 50, 50, true, NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc'),
      ('bicao', 'Bicão', 'Ouro', 3, 4990, 49900, NULL, NULL, true, NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc')
    """)

    # Migra valores antigos de platform_settings, se existirem
    execute("""
    UPDATE subscription_plans AS sp
    SET
      monthly_chat_opens_limit = COALESCE(ps.free_monthly_chat_opens, sp.monthly_chat_opens_limit),
      updated_at = NOW() AT TIME ZONE 'utc'
    FROM platform_settings ps
    WHERE ps.id = 1 AND sp.key = 'free'
    """)

    execute("""
    UPDATE subscription_plans AS sp
    SET
      monthly_price_cents = COALESCE(ps.plus_monthly_price_cents, sp.monthly_price_cents),
      annual_price_cents = COALESCE(ps.plus_annual_price_cents, sp.annual_price_cents),
      updated_at = NOW() AT TIME ZONE 'utc'
    FROM platform_settings ps
    WHERE ps.id = 1 AND sp.key = 'bicudo'
    """)

    rename table(:users), :plus_active_until, to: :subscription_active_until

    alter table(:users) do
      add :subscription_tier, :string, null: false, default: "free"
    end

    execute("""
    UPDATE users
    SET subscription_tier = 'bicao'
    WHERE subscription_active_until IS NOT NULL
      AND subscription_active_until > NOW() AT TIME ZONE 'utc'
      AND deleted_at IS NULL
    """)

    alter table(:plus_payments) do
      add :tier, :string
    end

    execute("""
    UPDATE plus_payments
    SET tier = 'bicao'
    WHERE tier IS NULL AND plan IN ('monthly', 'annual', 'manual')
    """)

    alter table(:plus_payments) do
      modify :tier, :string, null: false, default: "biquinho"
    end

    drop table(:platform_settings)
  end

  def down do
    create table(:platform_settings, primary_key: false) do
      add :id, :integer, primary_key: true, default: 1
      add :free_monthly_chat_opens, :integer, null: false, default: 5
      add :plus_monthly_price_cents, :integer, null: false, default: 1990
      add :plus_annual_price_cents, :integer, null: false, default: 19900
      timestamps(type: :utc_datetime)
    end

    execute("""
    INSERT INTO platform_settings (id, free_monthly_chat_opens, plus_monthly_price_cents, plus_annual_price_cents, inserted_at, updated_at)
    SELECT 1,
      COALESCE((SELECT monthly_chat_opens_limit FROM subscription_plans WHERE key = 'free'), 5),
      COALESCE((SELECT monthly_price_cents FROM subscription_plans WHERE key = 'bicudo'), 1990),
      COALESCE((SELECT annual_price_cents FROM subscription_plans WHERE key = 'bicudo'), 19900),
      NOW() AT TIME ZONE 'utc', NOW() AT TIME ZONE 'utc'
    """)

    alter table(:plus_payments) do
      remove :tier
    end

    alter table(:users) do
      remove :subscription_tier
    end

    rename table(:users), :subscription_active_until, to: :plus_active_until

    drop table(:subscription_plans)
  end
end
