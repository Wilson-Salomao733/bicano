defmodule Bico.ServiceAgreements.ServiceAgreement do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(
    draft pending_acceptance awaiting_payment paid_held completed released cancelled_before_pay disputed refunded
  )

  schema "service_agreements" do
    field :amount, :decimal
    field :fee_percent, :decimal
    field :status, :string

    field :service_address_text, :string
    field :notes, :string
    field :snapshot_text, :string
    field :snapshot_hash, :string
    field :completed_at, :utc_datetime
    field :released_at, :utc_datetime
    field :disputed_at, :utc_datetime
    field :dispute_notes, :string

    belongs_to :conversation, Bico.Chats.Conversation
    belongs_to :bico, Bico.Jobs.BicoJob
    belongs_to :hirer, Bico.Accounts.User
    belongs_to :provider, Bico.Accounts.User

    has_many :acceptances, Bico.ServiceAgreements.Acceptance, foreign_key: :service_agreement_id

    has_many :events, Bico.ServiceAgreements.Event, foreign_key: :service_agreement_id
    has_many :reviews, Bico.Reviews.Review, foreign_key: :service_agreement_id
    has_one :payment_intent, Bico.Payments.Intent, foreign_key: :service_agreement_id

    timestamps(type: :utc_datetime)
  end

  def create_changeset(agreement, attrs) do
    agreement
    |> cast(attrs, [
      :conversation_id,
      :bico_id,
      :hirer_id,
      :provider_id,
      :amount,
      :fee_percent,
      :service_address_text,
      :notes,
      :status
    ])
    |> validate_required([
      :conversation_id,
      :hirer_id,
      :provider_id,
      :amount,
      :fee_percent
    ])
    |> validate_number(:amount, greater_than: 0)
    |> validate_number(:fee_percent,
      greater_than_or_equal_to: 0,
      less_than: 100
    )
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:service_address_text, max: 2000)
    |> validate_length(:notes, max: 4000)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:bico_id)
    |> foreign_key_constraint(:hirer_id)
    |> foreign_key_constraint(:provider_id)
  end

  def put_snapshot(cs, snapshot_text, snapshot_hash) do
    cs
    |> put_change(:snapshot_text, snapshot_text)
    |> put_change(:snapshot_hash, snapshot_hash)
  end

  def transition_changeset(%__MODULE__{} = ag, attrs) do
    ag
    |> cast(attrs, [
      :status,
      :snapshot_text,
      :snapshot_hash,
      :completed_at,
      :released_at,
      :disputed_at,
      :dispute_notes
    ])
    |> validate_required([:status])
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:dispute_notes, max: 4000)
  end
end
