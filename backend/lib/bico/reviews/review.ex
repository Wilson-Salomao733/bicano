defmodule Bico.Reviews.Review do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "service_reviews" do
    field :rating, :integer
    field :comment, :string

    belongs_to :service_agreement, Bico.ServiceAgreements.ServiceAgreement
    belongs_to :conversation, Bico.Chats.Conversation
    belongs_to :reviewer, Bico.Accounts.User
    belongs_to :reviewee, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def create_changeset(review, attrs) do
    review
    |> cast(attrs, [
      :service_agreement_id,
      :conversation_id,
      :reviewer_id,
      :reviewee_id,
      :rating,
      :comment
    ])
    |> validate_required([:reviewer_id, :reviewee_id, :rating])
    |> validate_number(:rating, greater_than_or_equal_to: 1, less_than_or_equal_to: 5)
    |> validate_length(:comment, max: 1000)
    |> validate_agreement_or_conversation()
    |> foreign_key_constraint(:service_agreement_id)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:reviewer_id)
    |> foreign_key_constraint(:reviewee_id)
    |> unique_constraint([:service_agreement_id, :reviewer_id])
    |> unique_constraint([:conversation_id, :reviewer_id])
    |> check_constraint(:rating, name: :rating_between_1_and_5)
    |> check_constraint(:reviewee_id, name: :reviewer_cannot_review_self)
  end

  defp validate_agreement_or_conversation(changeset) do
    agreement_id = get_field(changeset, :service_agreement_id)
    conversation_id = get_field(changeset, :conversation_id)

    cond do
      agreement_id && conversation_id ->
        add_error(changeset, :base, "cannot attach both agreement and conversation")

      is_nil(agreement_id) && is_nil(conversation_id) ->
        add_error(changeset, :base, "agreement_or_conversation_required")

      true ->
        changeset
    end
  end
end
