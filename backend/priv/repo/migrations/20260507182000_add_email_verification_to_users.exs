defmodule Bico.Repo.Migrations.AddEmailVerificationToUsers do
  use Ecto.Migration

  def up do
    alter table(:users) do
      add :email_verified_at, :utc_datetime
      add :email_verification_token, :string
    end

    create unique_index(:users, [:email_verification_token],
             where: "email_verification_token IS NOT NULL"
           )

    execute("UPDATE users SET email_verified_at = NOW() WHERE email_verified_at IS NULL")
  end

  def down do
    drop_if_exists index(:users, [:email_verification_token],
                     where: "email_verification_token IS NOT NULL"
                   )

    alter table(:users) do
      remove :email_verification_token
      remove :email_verified_at
    end
  end
end
