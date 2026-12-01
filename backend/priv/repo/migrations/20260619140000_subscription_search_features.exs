defmodule Bico.Repo.Migrations.SubscriptionSearchFeatures do
  use Ecto.Migration

  def up do
    alter table(:subscription_plans) do
      add :can_search_bicos_by_title, :boolean, null: false, default: false
      add :bico_search_per_page, :integer, null: false, default: 10
      add :bico_search_max_pages, :integer, null: false, default: 3
    end

    execute("""
    UPDATE subscription_plans SET
      can_search_bicos_by_title = false,
      bico_search_per_page = 10,
      bico_search_max_pages = 3,
      can_search_people = false,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key IN ('free', 'biquinho')
    """)

    execute("""
    UPDATE subscription_plans SET
      can_search_bicos_by_title = true,
      bico_search_per_page = 10,
      bico_search_max_pages = 3,
      can_search_people = false,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'bicudo'
    """)

    execute("""
    UPDATE subscription_plans SET
      can_search_bicos_by_title = true,
      bico_search_per_page = 10,
      bico_search_max_pages = 3,
      can_search_people = true,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key = 'bicao'
    """)
  end

  def down do
    alter table(:subscription_plans) do
      remove :can_search_bicos_by_title
      remove :bico_search_per_page
      remove :bico_search_max_pages
    end
  end
end
