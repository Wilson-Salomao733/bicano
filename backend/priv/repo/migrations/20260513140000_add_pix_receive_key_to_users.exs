defmodule Bico.Repo.Migrations.AddPixReceiveKeyToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :pix_receive_key, :string, size: 255, null: true
    end
  end
end
