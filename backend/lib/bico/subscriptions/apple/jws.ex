defmodule Bico.Subscriptions.Apple.JWS do
  @moduledoc false

  @doc """
  Decodifica o payload JSON de um JWS (StoreKit / App Store Server API).
  A assinatura já foi validada indiretamente quando o JWS vem da API da Apple.
  """
  def decode_payload(jws) when is_binary(jws) do
    case String.split(jws, ".", parts: 3) do
      [_header, payload, _signature] ->
        with {:ok, json} <- decode_b64url(payload),
             {:ok, map} <- Jason.decode(json) do
          {:ok, map}
        else
          _ -> {:error, :invalid_jws}
        end

      _ ->
        {:error, :invalid_jws}
    end
  end

  def decode_payload(_), do: {:error, :invalid_jws}

  defp decode_b64url(data) do
    padding =
      case rem(byte_size(data), 4) do
        0 -> ""
        2 -> "=="
        3 -> "="
        _ -> ""
      end

    case Base.url_decode64(data <> padding, padding: false) do
      {:ok, bin} -> {:ok, bin}
      :error -> {:error, :invalid_jws}
    end
  end
end
