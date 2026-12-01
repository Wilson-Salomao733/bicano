defmodule BicoWeb.Admin.SubscriptionGrantController do
  use BicoWeb, :controller

  alias Bico.Subscriptions

  action_fallback BicoWeb.FallbackController

  @paid_tiers ~w(biquinho bicudo bicao)

  def grant(conn, %{"email" => email, "tier" => tier, "days" => days})
      when tier in @paid_tiers and is_integer(days) do
    case Subscriptions.grant_by_email(email, tier, days) do
      {:ok, user} ->
        json(conn, %{
          data: %{
            user: %{
              id: user.id,
              email: user.email,
              name: user.name,
              subscription: Subscriptions.status_json(user)
            }
          }
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  def grant(conn, %{"email" => email} = params) do
    tier = Map.get(params, "tier", "bicao")
    days = parse_days(Map.get(params, "days"))

    if tier in @paid_tiers and is_integer(days) and days > 0 do
      grant(conn, %{"email" => email, "tier" => tier, "days" => days})
    else
      {:error, :validation_failed}
    end
  end

  def grant(_conn, _params), do: {:error, :validation_failed}

  def revoke(conn, %{"email" => email}) do
    case Subscriptions.revoke_by_email(email) do
      {:ok, user} ->
        json(conn, %{
          data: %{
            user: %{
              id: user.id,
              email: user.email,
              name: user.name,
              subscription: Subscriptions.status_json(user)
            }
          }
        })

      {:error, reason} ->
        {:error, reason}
    end
  end

  def revoke(_conn, _params), do: {:error, :validation_failed}

  defp parse_days(d) when is_integer(d), do: d

  defp parse_days(d) when is_binary(d) do
    case Integer.parse(String.trim(d)) do
      {n, _} -> n
      :error -> nil
    end
  end

  defp parse_days(_), do: nil
end
