defmodule Bico.Repo.Migrations.AddProfileFieldsToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :avatar_url, :text
      add :bio, :text
    end
  end
end
