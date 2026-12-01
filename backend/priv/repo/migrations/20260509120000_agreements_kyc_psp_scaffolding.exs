defmodule Bico.Repo.Migrations.AgreementsKycPspScaffolding do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :cpf, :string
      add :date_of_birth, :date
      add :identity_verification_level, :string, null: false, default: "tier_1_syntax"
      add :kyc_notes, :text
      add :psp_recipient_ref, :string
    end

    create unique_index(:users, [:cpf], where: "cpf IS NOT NULL")

    create table(:service_agreements, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :conversation_id,
          references(:chat_conversations, type: :binary_id, on_delete: :restrict),
          null: false

      add :bico_id,
          references(:bicos, type: :binary_id, on_delete: :nilify_all)

      add :hirer_id, references(:users, type: :binary_id, on_delete: :restrict), null: false

      add :provider_id, references(:users, type: :binary_id, on_delete: :restrict), null: false

      add :amount, :decimal, precision: 14, scale: 2, null: false

      add :fee_percent, :decimal,
        precision: 5,
        scale: 2,
        null: false,
        default: 5.00

      add :status, :string, null: false, default: "pending_acceptance"

      add :service_address_text, :text
      add :notes, :text
      add :snapshot_text, :text
      add :snapshot_hash, :string
      add :completed_at, :utc_datetime
      add :released_at, :utc_datetime

      add :disputed_at, :utc_datetime
      add :dispute_notes, :text

      timestamps(type: :utc_datetime)
    end

    create index(:service_agreements, [:conversation_id])
    create index(:service_agreements, [:hirer_id])
    create index(:service_agreements, [:provider_id])
    create index(:service_agreements, [:status])

    create table(:service_agreement_acceptances, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :service_agreement_id,
          references(:service_agreements, type: :binary_id, on_delete: :delete_all),
          null: false

      add :user_id, references(:users, type: :binary_id, on_delete: :restrict), null: false

      add :accepted_at, :utc_datetime, null: false

      add :accept_ip, :string
      add :accept_user_agent, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:service_agreement_acceptances, [:service_agreement_id, :user_id])

    create table(:service_agreement_events, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :service_agreement_id,
          references(:service_agreements, type: :binary_id, on_delete: :delete_all),
          null: false

      add :actor_user_id, references(:users, type: :binary_id, on_delete: :nilify_all)

      add :kind, :string, null: false
      add :payload, :map, default: %{}

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:service_agreement_events, [:service_agreement_id])

    create table(:payment_intents, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :service_agreement_id,
          references(:service_agreements, type: :binary_id, on_delete: :delete_all),
          null: false

      add :psp_provider, :string, null: false
      add :psp_order_id, :string
      add :psp_charge_id, :string
      add :pix_copy_and_paste, :text

      add :amount_gross, :decimal, precision: 14, scale: 2, null: false
      add :platform_fee_amount, :decimal, precision: 14, scale: 2, null: false
      add :recipient_net_amount, :decimal, precision: 14, scale: 2, null: false

      add :status, :string, null: false, default: "draft"

      add :last_psp_payload, :map

      timestamps(type: :utc_datetime)
    end

    create unique_index(:payment_intents, [:service_agreement_id])
    create index(:payment_intents, [:status])
    create index(:payment_intents, [:psp_charge_id])

    create constraint(:service_agreements, :amount_must_be_positive, check: "amount > 0")

    create constraint(:service_agreements, :fee_percent_range,
             check: "fee_percent >= 0 and fee_percent < 100"
           )
  end
end
