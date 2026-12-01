defmodule Bico.Repo.Migrations.AddSearchKeywordsAndHomeAddressToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :search_keywords, {:array, :string}, null: false, default: []
      add :home_address_text, :string
      add :home_latitude, :float
      add :home_longitude, :float
    end

    create index(:users, [:home_latitude, :home_longitude])
    create index(:users, [:search_keywords], using: "GIN")
  end
end
