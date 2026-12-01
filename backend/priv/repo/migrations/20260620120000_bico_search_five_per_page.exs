defmodule Bico.Repo.Migrations.BicoSearchFivePerPage do
  use Ecto.Migration

  def up do
    execute("""
    UPDATE subscription_plans SET
      bico_search_per_page = 5,
      bico_search_max_pages = 6,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key IN ('bicudo', 'bicao')
    """)
  end

  def down do
    execute("""
    UPDATE subscription_plans SET
      bico_search_per_page = 10,
      bico_search_max_pages = 3,
      updated_at = NOW() AT TIME ZONE 'utc'
    WHERE key IN ('bicudo', 'bicao')
    """)
  end
end
