defmodule BicoWeb.UserSearchController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Accounts
  alias Bico.Subscriptions

  action_fallback BicoWeb.FallbackController

  def search(conn, params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      with :ok <- Subscriptions.assert_can_search_people(user) do
        q = params["q"] || params["query"] || ""
        page = parse_int(params["page"]) || 1
        limits = Subscriptions.bico_search_limits(user)
        lat = parse_float(params["latitude"] || params["lat"])
        lng = parse_float(params["longitude"] || params["lng"])

        cond do
          String.trim(q) == "" ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: %{message: "query_required"}})

          lat == nil or lng == nil ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: %{message: "location_required"}})

          true ->
            case Accounts.search_professionals(user.id, q,
                   page: page,
                   per_page: limits.per_page,
                   max_pages: limits.max_pages,
                   lat: lat,
                   lng: lng
                 ) do
              %{users: users, pagination: pagination} ->
                json(conn, %{data: %{users: users, pagination: pagination}})

              {:error, :location_required} ->
                conn
                |> put_status(:bad_request)
                |> json(%{error: %{message: "location_required"}})
            end
        end
      end
    end
  end

  def show(conn, %{"id" => id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      with :ok <- Subscriptions.assert_can_search_people(user),
           %{} = profile <- fetch_public_profile(id) do
        json(conn, %{data: %{user: profile}})
      else
        nil -> {:error, :not_found}
      end
    end
  end

  defp fetch_public_profile(id) do
    case Accounts.get_user(id) do
      nil ->
        nil

      u ->
        summary = Bico.Reviews.public_summary_for_user(u.id)
        plan = Subscriptions.plan_for_user(u)

        %{
          id: u.id,
          name: u.name,
          avatar_url: u.avatar_url,
          bio: u.bio,
          search_keywords: u.search_keywords || [],
          rating_average: summary.average,
          rating_count: summary.count,
          recent_reviews: summary.recent_reviews,
          tier: Subscriptions.effective_tier(u),
          tier_name: plan.name,
          metal_label: plan.metal_label
        }
    end
  end

  defp parse_int(nil), do: nil

  defp parse_int(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {i, _} -> i
      :error -> nil
    end
  end

  defp parse_int(v) when is_integer(v), do: v
  defp parse_int(_), do: nil

  defp parse_float(nil), do: nil

  defp parse_float(v) when is_binary(v) do
    case Float.parse(String.trim(v)) do
      {f, _} -> f
      :error -> nil
    end
  end

  defp parse_float(v) when is_integer(v), do: v * 1.0
  defp parse_float(v) when is_float(v), do: v
  defp parse_float(_), do: nil
end
