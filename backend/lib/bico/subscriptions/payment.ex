defmodule Bico.Subscriptions.Payment do
  use Ecto.Schema
  import Ecto.Changeset

  alias Bico.Subscriptions.Plan

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @billing_periods ~w(monthly annual manual)
  @statuses ~w(pending paid expired cancelled)

  schema "plus_payments" do
    field :tier, :string
    field :plan, :string
    field :status, :string, default: "pending"
    field :amount_cents, :integer
    field :psp_provider, :string
    field :psp_charge_id, :string
    field :pix_copy_and_paste, :string
    field :apple_product_id, :string
    field :apple_transaction_id, :string
    field :apple_original_transaction_id, :string
    field :paid_at, :utc_datetime
    field :period_start, :utc_datetime
    field :period_end, :utc_datetime

    belongs_to :user, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def billing_periods, do: @billing_periods

  def create_changeset(payment, attrs) do
    payment
    |> cast(attrs, [:user_id, :tier, :plan, :amount_cents, :status])
    |> validate_required([:user_id, :tier, :plan, :amount_cents])
    |> validate_inclusion(:tier, Plan.paid_tiers())
    |> validate_inclusion(:plan, @billing_periods)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:amount_cents, greater_than_or_equal_to: 0)
  end

  def psp_changeset(payment, attrs) do
    payment
    |> cast(attrs, [:psp_provider, :psp_charge_id, :pix_copy_and_paste, :status])
    |> validate_inclusion(:status, @statuses)
  end

  def apple_changeset(payment, attrs) do
    payment
    |> cast(attrs, [
      :psp_provider,
      :psp_charge_id,
      :apple_product_id,
      :apple_transaction_id,
      :apple_original_transaction_id,
      :status
    ])
    |> validate_inclusion(:status, @statuses)
  end

  def paid_changeset(payment, attrs) do
    payment
    |> cast(attrs, [:status, :paid_at, :period_start, :period_end])
    |> validate_required([:status, :paid_at, :period_start, :period_end])
    |> validate_inclusion(:status, @statuses)
  end
end
