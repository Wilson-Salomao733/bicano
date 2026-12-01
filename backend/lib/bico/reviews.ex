defmodule Bico.Reviews do
  @moduledoc false

  import Ecto.Query, warn: false

  alias Bico.Accounts.User
  alias Bico.Chats
  alias Bico.Chats.Conversation
  alias Bico.Repo
  alias Bico.Reviews.Review
  alias Bico.ServiceAgreements.ServiceAgreement

  def create_for_conversation(%User{} = reviewer, conversation_id, attrs) when is_map(attrs) do
    rating = Map.get(attrs, "rating") || Map.get(attrs, :rating)
    comment = Map.get(attrs, "comment") || Map.get(attrs, :comment)

    with {:ok, %Conversation{} = conversation} <-
           Chats.fetch_participant_conversation(conversation_id, reviewer.id),
         {:ok, reviewee_id} <- reviewee_for_conversation(conversation, reviewer.id) do
      %Review{}
      |> Review.create_changeset(%{
        conversation_id: conversation.id,
        reviewer_id: reviewer.id,
        reviewee_id: reviewee_id,
        rating: rating,
        comment: normalize_comment(comment)
      })
      |> Repo.insert()
    else
      {:error, :not_found} -> {:error, :not_found}
      {:error, %Ecto.Changeset{} = cs} -> {:error, cs}
      {:error, _} = err -> err
    end
  end

  def create_for_agreement(%User{} = reviewer, agreement_id, attrs) when is_map(attrs) do
    rating = Map.get(attrs, "rating") || Map.get(attrs, :rating)
    comment = Map.get(attrs, "comment") || Map.get(attrs, :comment)

    with %ServiceAgreement{} = agreement <- Repo.get(ServiceAgreement, agreement_id),
         :ok <- assert_reviewer_participates(agreement, reviewer.id),
         :ok <- assert_reviewable(agreement),
         {:ok, reviewee_id} <- reviewee_for(agreement, reviewer.id) do
      %Review{}
      |> Review.create_changeset(%{
        service_agreement_id: agreement.id,
        reviewer_id: reviewer.id,
        reviewee_id: reviewee_id,
        rating: rating,
        comment: normalize_comment(comment)
      })
      |> Repo.insert()
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def my_conversation_review_json(reviewer_id, conversation_id)
      when is_binary(reviewer_id) and is_binary(conversation_id) do
    case Repo.one(
           from r in Review,
             where: r.conversation_id == ^conversation_id and r.reviewer_id == ^reviewer_id,
             select: r
         ) do
      nil -> nil
      %Review{} = review -> %{rating: review.rating, inserted_at: review.inserted_at}
    end
  end

  def public_summary_for_user(user_id) when is_binary(user_id) do
    reviews =
      from(r in Review,
        where: r.reviewee_id == ^user_id,
        order_by: [desc: r.inserted_at],
        preload: [:reviewer]
      )
      |> Repo.all()

    count = length(reviews)

    average =
      case count do
        0 ->
          nil

        _ ->
          reviews
          |> Enum.map(& &1.rating)
          |> Enum.sum()
          |> Kernel./(count)
          |> Float.round(1)
      end

    %{
      average: average,
      count: count,
      recent_reviews: reviews |> Enum.take(3) |> Enum.map(&public_review/1)
    }
  end

  def public_review(%Review{} = review) do
    %{
      id: review.id,
      service_agreement_id: review.service_agreement_id,
      conversation_id: review.conversation_id,
      reviewer_id: review.reviewer_id,
      reviewee_id: review.reviewee_id,
      reviewer_name: reviewer_name(review),
      rating: review.rating,
      comment: review.comment,
      inserted_at: review.inserted_at
    }
  end

  defp reviewer_name(%Review{reviewer: %User{name: name}}), do: name
  defp reviewer_name(_), do: nil

  defp assert_reviewer_participates(%ServiceAgreement{} = agreement, user_id) do
    if user_id in [agreement.hirer_id, agreement.provider_id],
      do: :ok,
      else: {:error, :forbidden}
  end

  defp assert_reviewable(%ServiceAgreement{status: "released"}), do: :ok
  defp assert_reviewable(_), do: {:error, :agreement_not_reviewable}

  defp reviewee_for_conversation(%Conversation{} = conversation, user_id) do
    cond do
      conversation.requester_id == user_id -> {:ok, conversation.worker_id}
      conversation.worker_id == user_id -> {:ok, conversation.requester_id}
      true -> {:error, :forbidden}
    end
  end

  defp reviewee_for(%ServiceAgreement{hirer_id: user_id, provider_id: reviewee_id}, user_id),
    do: {:ok, reviewee_id}

  defp reviewee_for(%ServiceAgreement{hirer_id: reviewee_id, provider_id: user_id}, user_id),
    do: {:ok, reviewee_id}

  defp reviewee_for(_, _), do: {:error, :forbidden}

  defp normalize_comment(nil), do: nil

  defp normalize_comment(comment) when is_binary(comment) do
    case String.trim(comment) do
      "" -> nil
      text -> text
    end
  end

  defp normalize_comment(comment), do: comment |> to_string() |> normalize_comment()
end
