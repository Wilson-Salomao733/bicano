defmodule Bico.Payments.Intent do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(draft awaiting_payment awaiting_psp_confirmation paid payout_pending released failed cancelled)

  schema "payment_intents" do
    field :psp_provider, :string
    field :psp_order_id, :string
    field :psp_charge_id, :string
    field :pix_copy_and_paste, :string

    field :amount_gross, :decimal
    field :platform_fee_amount, :decimal
    field :recipient_net_amount, :decimal

    field :status, :string
    field :last_psp_payload, :map

    belongs_to :service_agreement, Bico.ServiceAgreements.ServiceAgreement

    timestamps(type: :utc_datetime)
  end

  def insert_changeset(row, attrs) do
    row
    |> cast(attrs, [
      :service_agreement_id,
      :psp_provider,
      :psp_order_id,
      :psp_charge_id,
      :pix_copy_and_paste,
      :amount_gross,
      :platform_fee_amount,
      :recipient_net_amount,
      :status,
      :last_psp_payload
    ])
    |> validate_required([
      :service_agreement_id,
      :psp_provider,
      :amount_gross,
      :platform_fee_amount,
      :recipient_net_amount,
      :status
    ])
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:service_agreement_id)
    |> unique_constraint(:service_agreement_id)
  end

  def update_changeset(intent, attrs) do
    intent
    |> cast(attrs, [
      :psp_provider,
      :psp_order_id,
      :psp_charge_id,
      :pix_copy_and_paste,
      :status,
      :last_psp_payload,
      :platform_fee_amount,
      :recipient_net_amount
    ])
    |> validate_inclusion(:status, @statuses)
  end
end
