defmodule Bico.Maps.Geocode do
  @moduledoc "Server-side Geocoding API (Google Maps Platform)."

  @geocode_url "https://maps.googleapis.com/maps/api/geocode/json"

  @doc """
  Forward geocode: free-text address → coordinates.
  """
  @spec forward(String.t()) :: {:ok, map()} | {:error, atom()}
  def forward(address) when is_binary(address) do
    q = String.trim(address)

    with {:ok, key} <- api_key(),
         true <- q != "" do
      case Req.get(@geocode_url, params: [address: q, key: key]) do
        {:ok, %Req.Response{status: 200, body: %{"status" => "OK", "results" => [first | _]}}} ->
          loc = get_in(first, ["geometry", "location"]) || %{}
          lat = loc["lat"]
          lng = loc["lng"]

          if is_number(lat) and is_number(lng) do
            {:ok,
             %{
               latitude: lat * 1.0,
               longitude: lng * 1.0,
               formatted_address: first["formatted_address"]
             }}
          else
            {:error, :geocode_parse_error}
          end

        {:ok, %Req.Response{status: 200, body: %{"status" => "ZERO_RESULTS"}}} ->
          {:error, :geocode_zero_results}

        {:ok, %Req.Response{status: 200, body: %{"status" => reason}}} when is_binary(reason) ->
          {:error, {:geocode_api, String.downcase(reason)}}

        _ ->
          {:error, :geocode_request_failed}
      end
    else
      false -> {:error, :invalid_query}
      err -> err
    end
  end

  def forward(_), do: {:error, :invalid_query}

  @doc """
  Reverse geocode: lat,lng → formatted address text.
  """
  @spec reverse(float(), float()) :: {:ok, map()} | {:error, atom()}
  def reverse(lat, lng) when is_number(lat) and is_number(lng) do
    with {:ok, key} <- api_key() do
      latlng = "#{lat},#{lng}"

      case Req.get(@geocode_url, params: [latlng: latlng, key: key]) do
        {:ok, %Req.Response{status: 200, body: %{"status" => "OK", "results" => [first | _]}}} ->
          loc = get_in(first, ["geometry", "location"]) || %{}

          {:ok,
           %{
             latitude: (loc["lat"] || lat) * 1.0,
             longitude: (loc["lng"] || lng) * 1.0,
             formatted_address: first["formatted_address"]
           }}

        {:ok, %Req.Response{status: 200, body: %{"status" => "ZERO_RESULTS"}}} ->
          {:error, :geocode_zero_results}

        {:ok, %Req.Response{status: 200, body: %{"status" => reason}}} when is_binary(reason) ->
          {:error, {:geocode_api, String.downcase(reason)}}

        _ ->
          {:error, :geocode_request_failed}
      end
    end
  end

  defp api_key do
    case Application.get_env(:bico, :google_maps_api_key) |> to_string() |> String.trim() do
      "" -> {:error, :maps_api_not_configured}
      k -> {:ok, k}
    end
  end
end
