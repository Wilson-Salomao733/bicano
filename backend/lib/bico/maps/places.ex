defmodule Bico.Maps.Places do
  @moduledoc "Server-side Places Autocomplete (Google Maps Platform)."

  @autocomplete_url "https://maps.googleapis.com/maps/api/place/autocomplete/json"

  @doc """
  Address autocomplete: partial free-text → list of place predictions.

  Returns `{:ok, [%{description: String.t(), place_id: String.t()}]}`.
  """
  @spec autocomplete(String.t()) :: {:ok, [map()]} | {:error, atom() | {atom(), String.t()}}
  def autocomplete(input) when is_binary(input) do
    q = String.trim(input)

    with {:ok, key} <- api_key(),
         true <- String.length(q) >= 20 do
      params = [
        input: q,
        key: key,
        language: "pt-BR",
        components: "country:br"
      ]

      case Req.get(@autocomplete_url, params: params) do
        {:ok, %Req.Response{status: 200, body: %{"status" => "OK", "predictions" => preds}}}
        when is_list(preds) ->
          {:ok, Enum.map(preds, &normalize_prediction/1)}

        {:ok, %Req.Response{status: 200, body: %{"status" => "ZERO_RESULTS"}}} ->
          {:ok, []}

        {:ok, %Req.Response{status: 200, body: %{"status" => reason}}} when is_binary(reason) ->
          {:error, {:places_api, String.downcase(reason)}}

        _ ->
          {:error, :places_request_failed}
      end
    else
      false -> {:error, :invalid_query}
      err -> err
    end
  end

  def autocomplete(_), do: {:error, :invalid_query}

  defp normalize_prediction(pred) when is_map(pred) do
    %{
      description: pred["description"],
      place_id: pred["place_id"]
    }
  end

  defp api_key do
    case Application.get_env(:bico, :google_maps_api_key) |> to_string() |> String.trim() do
      "" -> {:error, :maps_api_not_configured}
      k -> {:ok, k}
    end
  end
end
