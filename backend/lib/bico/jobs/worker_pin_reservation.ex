defmodule Bico.Jobs.WorkerPinReservation do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "worker_pin_reservations" do
    belongs_to :worker, Bico.Accounts.User
    belongs_to :bico, Bico.Jobs.BicoJob

    timestamps(type: :utc_datetime)
  end

  def changeset(reservation, attrs) do
    reservation
    |> cast(attrs, [:worker_id, :bico_id])
    |> validate_required([:worker_id, :bico_id])
    |> unique_constraint(:bico_id)
    |> foreign_key_constraint(:worker_id)
    |> foreign_key_constraint(:bico_id)
  end
end
