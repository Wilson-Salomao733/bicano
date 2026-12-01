defmodule Bico.Repo.Migrations.AddAppleFieldsToPlusPayments do
  use Ecto.Migration

  def change do
    alter table(:plus_payments) do
      add :apple_product_id, :string
      add :apple_transaction_id, :string
      add :apple_original_transaction_id, :string
    end

    create unique_index(:plus_payments, [:apple_transaction_id],
             where: "apple_transaction_id IS NOT NULL"
           )

    create index(:plus_payments, [:apple_original_transaction_id],
             where: "apple_original_transaction_id IS NOT NULL"
           )
  end
end
