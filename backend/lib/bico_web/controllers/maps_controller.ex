defmodule BicoWeb.MapsController do
  use BicoWeb, :controller

  alias Bico.Maps.Geocode
  alias Bico.Maps.Places

  def autocomplete(conn, %{"input" => input}) when is_binary(input) and input != "" do
    case Places.autocomplete(input) do
      {:ok, predictions} ->
        json(conn, %{data: %{predictions: predictions}})

      {:error, :invalid_query} ->
        json(conn, %{data: %{predictions: []}})

      {:error, :maps_api_not_configured} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{error: %{message: "maps_api_not_configured"}})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{message: "autocomplete_failed", reason: inspect(reason)}})
    end
  end

  def autocomplete(conn, _params) do
    json(conn, %{data: %{predictions: []}})
  end

  def geocode_forward(conn, %{"address" => address}) when is_binary(address) and address != "" do
    case Geocode.forward(address) do
      {:ok, %{latitude: lat, longitude: lng, formatted_address: fa}} ->
        json(conn, %{data: %{latitude: lat, longitude: lng, formatted_address: fa}})

      {:error, :maps_api_not_configured} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{error: %{message: "maps_api_not_configured"}})

      {:error, :invalid_query} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "address_invalid"}})

      {:error, :geocode_zero_results} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: %{message: "geocode_zero_results"}})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{message: "geocode_failed", reason: inspect(reason)}})
    end
  end

  def geocode_forward(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "address_required"}})
  end

  def geocode_reverse(conn, params) do
    lat =
      parse_float(params["latitude"] || params["lat"])

    lng =
      parse_float(params["longitude"] || params["lng"])

    cond do
      lat == nil or lng == nil ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "lat_lng_required"}})

      abs(lat) > 90 or abs(lng) > 180 ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "invalid_coordinates"}})

      true ->
        case Geocode.reverse(lat, lng) do
          {:ok, %{formatted_address: fa} = payload} ->
            json(conn, %{
              data: %{
                latitude: payload.latitude,
                longitude: payload.longitude,
                formatted_address: fa
              }
            })

          {:error, :maps_api_not_configured} ->
            conn
            |> put_status(:service_unavailable)
            |> json(%{error: %{message: "maps_api_not_configured"}})

          {:error, :geocode_zero_results} ->
            conn
            |> put_status(:not_found)
            |> json(%{error: %{message: "geocode_zero_results"}})

          {:error, reason} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: %{message: "geocode_failed", reason: inspect(reason)}})
        end
    end
  end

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
