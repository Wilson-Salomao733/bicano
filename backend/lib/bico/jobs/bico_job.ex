defmodule Bico.Jobs.BicoJob do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "bicos" do
    field :title, :string
    field :description, :string
    field :latitude, :float
    field :longitude, :float
    field :address_text, :string
    field :pay_estimate, :decimal
    field :status, :string, default: "open"
    field :featured_until, :utc_datetime
    field :applications_closed_at, :utc_datetime
    belongs_to :applications_closed_by, Bico.Accounts.User

    belongs_to :user, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def create_changeset(job, attrs) do
    job
    |> cast(attrs, [
      :title,
      :description,
      :latitude,
      :longitude,
      :address_text,
      :pay_estimate,
      :status
    ])
    |> validate_required([:title, :description, :latitude, :longitude])
    |> validate_length(:title, min: 2, max: 200)
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_inclusion(:status, ~w(open filled cancelled))
    |> foreign_key_constraint(:user_id)
  end

  def update_changeset(job, attrs) do
    job
    |> cast(attrs, [
      :title,
      :description,
      :latitude,
      :longitude,
      :address_text,
      :pay_estimate,
      :status
    ])
    |> validate_length(:title, min: 2, max: 200)
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_inclusion(:status, ~w(open filled cancelled))
    |> validate_required([:latitude, :longitude])
  end
end
