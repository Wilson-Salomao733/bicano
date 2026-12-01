defmodule BicoWeb.Admin.SubscriptionPlansController do
  use BicoWeb, :controller

  alias Bico.Subscriptions

  action_fallback BicoWeb.FallbackController

  def index(conn, _params) do
    plans = Subscriptions.list_plans()
    json(conn, %{data: %{plans: Subscriptions.plans_public_json(plans)}})
  end

  @tiers ~w(free biquinho bicudo bicao)

  def update(conn, %{"key" => key} = params) when key in @tiers do
    attrs =
      params
      |> Map.take([
        "name",
        "metal_label",
        "sort_order",
        "monthly_price_cents",
        "annual_price_cents",
        "daily_bico_access_limit",
        "search_radius_km",
        "can_search_people",
        "can_search_bicos_by_title",
        "bico_search_per_page",
        "bico_search_max_pages",
        "max_search_keywords"
      ])
      |> parse_attrs()

    case Subscriptions.update_plan(key, attrs) do
      {:ok, plan} ->
        json(conn, %{data: %{plan: Subscriptions.plan_public_json(plan)}})

      {:error, %Ecto.Changeset{}} ->
        {:error, :validation_failed}
    end
  end

  def update(_conn, _params), do: {:error, :validation_failed}

  defp parse_attrs(attrs) do
    Enum.reduce(attrs, %{}, fn
      {k, v}, acc when k in ["can_search_people", "can_search_bicos_by_title"] ->
        Map.put(acc, k, v == true or v == "true" or v == "1")

      {k, v}, acc when k in ["daily_bico_access_limit", "search_radius_km"] and v in ["", nil] ->
        Map.put(acc, k, nil)

      {k, v}, acc
      when is_binary(v) and
             k in ~w(sort_order monthly_price_cents annual_price_cents daily_bico_access_limit search_radius_km bico_search_per_page bico_search_max_pages max_search_keywords) ->
        case Integer.parse(String.trim(v)) do
          {n, _} -> Map.put(acc, k, n)
          :error -> Map.put(acc, k, v)
        end

      {k, v}, acc ->
        Map.put(acc, k, v)
    end)
  end
end
