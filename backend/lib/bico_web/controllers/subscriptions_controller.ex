defmodule BicoWeb.SubscriptionsController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Subscriptions

  @paid_tiers ~w(biquinho bicudo bicao)
  @billing_periods ~w(monthly annual)

  action_fallback BicoWeb.FallbackController

  def plans(conn, _params) do
    plans = Subscriptions.list_plans()

    json(conn, %{
      data: %{
        plans: Subscriptions.plans_public_json(plans)
      }
    })
  end

  def status(conn, _params) do
    user = current_resource(conn)

    json(conn, %{
      data: %{
        subscription: Subscriptions.status_json(user),
        plans: Subscriptions.plans_public_json(Subscriptions.list_plans())
      }
    })
  end

  def checkout(conn, params) do
    user = current_resource(conn)
    tier = Map.get(params, "tier")
    billing_period = Map.get(params, "billing_period") || Map.get(params, "plan")

    cond do
      tier in @paid_tiers and billing_period in @billing_periods ->
        case Subscriptions.create_checkout(user, tier, billing_period) do
          {:ok, payment} ->
            conn
            |> put_status(:created)
            |> json(%{data: %{payment: Subscriptions.payment_public_json(payment)}})

          {:error, reason} ->
            {:error, reason}
        end

      is_binary(tier) and tier in @paid_tiers ->
        {:error, :validation_failed}

      true ->
        {:error, :validation_failed}
    end
  end

  def show_payment(conn, %{"id" => id}) do
    user = current_resource(conn)

    with {:ok, payment} <- Subscriptions.get_payment_for_user(id, user) do
      json(conn, %{data: %{payment: Subscriptions.payment_public_json(payment)}})
    end
  end

  def apple_verify(conn, params) do
    user = current_resource(conn)

    case Subscriptions.verify_apple_purchase(user, params) do
      {:ok, user} ->
        json(conn, %{
          data: %{
            subscription: Subscriptions.status_json(user)
          }
        })

      {:error, reason} ->
        {:error, reason}
    end
  end
end
