defmodule Bico.ServiceAgreements.Acceptance do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "service_agreement_acceptances" do
    field :accepted_at, :utc_datetime
    field :accept_ip, :string
    field :accept_user_agent, :string

    belongs_to :service_agreement, Bico.ServiceAgreements.ServiceAgreement
    belongs_to :user, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:service_agreement_id, :user_id, :accepted_at, :accept_ip, :accept_user_agent])
    |> validate_required([:service_agreement_id, :user_id, :accepted_at])
    |> validate_length(:accept_ip, max: 64)
    |> validate_length(:accept_user_agent, max: 2048)
    |> foreign_key_constraint(:service_agreement_id)
    |> foreign_key_constraint(:user_id)
    |> unique_constraint([:service_agreement_id, :user_id])
  end
end
