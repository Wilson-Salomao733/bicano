defmodule Bico.Moderation.UserReport do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(open reviewing actioned dismissed)

  schema "user_reports" do
    field :reason, :string
    field :details, :string
    field :status, :string, default: "open"

    belongs_to :reporter, Bico.Accounts.User
    belongs_to :reported_user, Bico.Accounts.User
    belongs_to :conversation, Bico.Chats.Conversation

    timestamps(type: :utc_datetime)
  end

  def changeset(report, attrs) do
    report
    |> cast(attrs, [:reporter_id, :reported_user_id, :conversation_id, :reason, :details, :status])
    |> validate_required([:reporter_id, :reported_user_id, :reason])
    |> validate_length(:reason, min: 2, max: 120)
    |> validate_length(:details, max: 4000)
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:reporter_id)
    |> foreign_key_constraint(:reported_user_id)
    |> foreign_key_constraint(:conversation_id)
  end
end
