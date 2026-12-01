defmodule Bico.Auth.GoogleToken do
  @moduledoc false

  @spec verify(binary(), binary()) :: {:ok, map()} | {:error, :invalid_google_token}
  def verify(id_token, expected_client_id)
      when is_binary(id_token) and is_binary(expected_client_id) do
    url = "https://oauth2.googleapis.com/tokeninfo"

    case Req.get(url, params: [id_token: id_token]) do
      {:ok, %Req.Response{status: 200, body: body}} when is_map(body) ->
        verified = Map.get(body, "email_verified") in ["true", true]
        audience = Map.get(body, "aud")

        cond do
          audience != expected_client_id ->
            {:error, :invalid_google_token}

          not verified ->
            {:error, :invalid_google_token}

          blank?(Map.get(body, "sub")) or blank?(Map.get(body, "email")) ->
            {:error, :invalid_google_token}

          true ->
            {:ok, body}
        end

      _ ->
        {:error, :invalid_google_token}
    end
  end

  def verify(_, _), do: {:error, :invalid_google_token}

  defp blank?(v), do: v in [nil, ""]
end
