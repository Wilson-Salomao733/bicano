defmodule Bico.Repo.Migrations.AddMaxSearchKeywordsToSubscriptionPlans do
  use Ecto.Migration

  def up do
    alter table(:subscription_plans) do
      add :max_search_keywords, :integer, null: false, default: 2
    end

    execute("""
    UPDATE subscription_plans SET
      max_search_keywords = 2,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'free'
    """)

    execute("""
    UPDATE subscription_plans SET
      max_search_keywords = 4,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'biquinho'
    """)

    execute("""
    UPDATE subscription_plans SET
      max_search_keywords = 7,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'bicudo'
    """)

    execute("""
    UPDATE subscription_plans SET
      max_search_keywords = 10,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'bicao'
    """)
  end

  def down do
    alter table(:subscription_plans) do
      remove :max_search_keywords
    end
  end
end
