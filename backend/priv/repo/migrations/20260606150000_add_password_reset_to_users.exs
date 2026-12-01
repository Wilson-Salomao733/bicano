defmodule Bico.Repo.Migrations.AddPasswordResetToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :password_reset_token, :string
      add :password_reset_sent_at, :utc_datetime
    end

    create unique_index(:users, [:password_reset_token],
             where: "password_reset_token IS NOT NULL"
           )
  end
end
