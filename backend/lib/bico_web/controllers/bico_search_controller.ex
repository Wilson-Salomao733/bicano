defmodule BicoWeb.BicoSearchController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Jobs
  alias Bico.Subscriptions

  action_fallback BicoWeb.FallbackController

  def index(conn, params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      with :ok <- Subscriptions.assert_can_search_bicos_by_title(user) do
        q = params["q"] || params["query"] || ""
        page = parse_int(params["page"]) || 1
        limits = Subscriptions.bico_search_limits(user)
        unlimited? = unlimited_radius?(params)

        cond do
          String.trim(q) == "" ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: %{message: "query_required"}})

          unlimited? ->
            lat = parse_float(params["latitude"] || params["lat"])
            lng = parse_float(params["longitude"] || params["lng"])

            if lat == nil or lng == nil do
              conn
              |> put_status(:bad_request)
              |> json(%{error: %{message: "lat_lng_required"}})
            else
              %{results: results, pagination: pagination} =
                Jobs.search_by_title_by_proximity(lat, lng, q,
                  page: page,
                  per_page: limits.per_page,
                  max_pages: limits.max_pages
                )

              json(conn, %{data: %{bicos: encode_search_results(results), pagination: pagination}})
            end

          true ->
            lat = parse_float(params["latitude"] || params["lat"])
            lng = parse_float(params["longitude"] || params["lng"])

            if lat == nil or lng == nil do
              conn
              |> put_status(:bad_request)
              |> json(%{error: %{message: "lat_lng_required"}})
            else
              radius = Subscriptions.bico_title_search_radius(user, params)

              %{results: results, pagination: pagination} =
                Jobs.search_by_title_nearby(lat, lng, radius, q,
                  page: page,
                  per_page: limits.per_page,
                  max_pages: limits.max_pages
                )

              json(conn, %{data: %{bicos: encode_search_results(results), pagination: pagination}})
            end
        end
      end
    end
  end

  defp unlimited_radius?(params) when is_map(params) do
    Map.get(params, "unlimited_radius") in [true, "true", "1", 1] or
      Map.get(params, :unlimited_radius) in [true, "true", "1", 1]
  end

  defp encode_search_results(results) do
    Enum.map(results, fn %{bico: j, distance_km: d} ->
      job_public_json(j)
      |> maybe_put_distance(d)
    end)
  end

  defp maybe_put_distance(json, nil), do: json
  defp maybe_put_distance(json, d), do: Map.put(json, :distance_km, d)

  defp job_public_json(job) do
    owner = job_owner_json(job)

    %{
      id: job.id,
      title: job.title,
      description: job.description,
      latitude: job.latitude,
      longitude: job.longitude,
      address_text: job.address_text,
      pay_estimate: decimal_to_optional_float(job.pay_estimate),
      status: job.status,
      user_id: job.user_id,
      owner: owner,
      owner_name: owner && owner.name,
      owner_avatar_url: owner && owner.avatar_url,
      inserted_at: job.inserted_at,
      updated_at: job.updated_at
    }
  end

  defp job_owner_json(%{user: %{id: id, name: name, avatar_url: avatar_url}})
       when not is_nil(id) do
    %{id: id, name: name, avatar_url: avatar_url}
  end

  defp job_owner_json(_), do: nil

  defp decimal_to_optional_float(nil), do: nil

  defp decimal_to_optional_float(%Decimal{} = d),
    do: d |> Decimal.to_float() |> then(&Float.round(&1, 2))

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

  defp parse_int(nil), do: nil

  defp parse_int(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {i, _} -> i
      :error -> nil
    end
  end

  defp parse_int(v) when is_integer(v), do: v
  defp parse_int(_), do: nil
end
