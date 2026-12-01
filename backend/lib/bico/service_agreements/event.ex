defmodule Bico.ServiceAgreements.Event do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "service_agreement_events" do
    field :kind, :string
    field :payload, :map

    belongs_to :service_agreement, Bico.ServiceAgreements.ServiceAgreement
    belongs_to :actor_user, Bico.Accounts.User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:service_agreement_id, :actor_user_id, :kind, :payload])
    |> validate_required([:service_agreement_id, :kind])
    |> validate_length(:kind, max: 80)
    |> foreign_key_constraint(:service_agreement_id)
    |> foreign_key_constraint(:actor_user_id)
  end
end
