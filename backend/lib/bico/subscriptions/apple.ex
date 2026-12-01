defmodule Bico.Subscriptions.Apple do
  @moduledoc """
  Cliente App Store Server API para validar transações de assinatura (StoreKit 2).
  """

  alias Bico.Subscriptions.Apple.JWS
  alias Bico.Subscriptions.Apple.Products

  @production_base "https://api.storekit.itunes.apple.com"
  @sandbox_base "https://api.storekit-sandbox.itunes.apple.com"

  def configured? do
    issuer_id() != nil and key_id() != nil and private_key_pem() != nil and bundle_id() != nil
  end

  def issuer_id, do: app_config(:apple_issuer_id)
  def key_id, do: app_config(:apple_key_id)
  def bundle_id, do: app_config(:apple_bundle_id)

  def private_key_pem do
    case app_config(:apple_private_key) do
      nil ->
        nil

      pem when is_binary(pem) ->
        pem
        |> String.trim()
        |> String.replace("\\n", "\n")
    end
  end

  @doc """
  Busca e decodifica uma transação na Apple (produção, depois sandbox).
  Retorna mapa com campos normalizados.
  """
  def fetch_transaction(transaction_id) when is_binary(transaction_id) do
    transaction_id = String.trim(transaction_id)

    if transaction_id == "" do
      {:error, :validation_failed}
    else
      with :ok <- assert_configured(),
           {:ok, payload} <- fetch_from_environments(transaction_id) do
        normalize_transaction(payload)
      end
    end
  end

  def fetch_transaction(_), do: {:error, :validation_failed}

  @doc """
  Decodifica `signedTransactionInfo` enviado pelo app (JWS StoreKit 2).
  """
  def decode_signed_transaction_info(jws) when is_binary(jws) do
    with {:ok, payload} <- JWS.decode_payload(jws) do
      normalize_transaction(payload)
    end
  end

  def decode_signed_transaction_info(_), do: {:error, :invalid_jws}

  defp fetch_from_environments(transaction_id) do
    case get_transaction_info(@production_base, transaction_id) do
      {:ok, payload} ->
        {:ok, payload}

      {:error, :not_found} ->
        get_transaction_info(@sandbox_base, transaction_id)

      other ->
        other
    end
  end

  defp get_transaction_info(base_url, transaction_id) do
    with {:ok, token} <- api_jwt(),
         {:ok, %{status: 200, body: %{"signedTransactionInfo" => jws}}} <-
           Req.get("#{base_url}/inApps/v1/transactions/#{transaction_id}",
             headers: [{"Authorization", "Bearer #{token}"}]
           ),
         {:ok, payload} <- JWS.decode_payload(jws) do
      {:ok, payload}
    else
      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} when status in 400..499 ->
        {:error, {:apple_http, status, inspect(body)}}

      {:ok, %{status: status, body: body}} ->
        {:error, {:apple_http, status, inspect(body)}}

      {:error, reason} ->
        {:error, {:apple_req, reason}}

      _ ->
        {:error, :apple_invalid_transaction}
    end
  end

  defp normalize_transaction(payload) when is_map(payload) do
    product_id = Map.get(payload, "productId")
    bundle_id = Map.get(payload, "bundleId")

    with {:ok, product} <- Products.parse_product_id(product_id),
         :ok <- assert_bundle_id(bundle_id) do
      {:ok,
       %{
         product_id: product_id,
         tier: product.tier,
         billing_period: product.billing_period,
         transaction_id: Map.get(payload, "transactionId"),
         original_transaction_id: Map.get(payload, "originalTransactionId"),
         purchase_date: ms_to_datetime(Map.get(payload, "purchaseDate")),
         expires_date: ms_to_datetime(Map.get(payload, "expiresDate")),
         environment: Map.get(payload, "environment")
       }}
    else
      {:error, :unknown_product_id} -> {:error, :apple_unknown_product}
      {:error, :bundle_mismatch} -> {:error, :apple_bundle_mismatch}
      error -> error
    end
  end

  defp normalize_transaction(_), do: {:error, :apple_invalid_transaction}

  defp assert_bundle_id(nil), do: {:error, :apple_invalid_transaction}

  defp assert_bundle_id(received) do
    expected = bundle_id()

    if is_binary(expected) and expected != "" and received == expected do
      :ok
    else
      {:error, :bundle_mismatch}
    end
  end

  defp ms_to_datetime(nil), do: nil

  defp ms_to_datetime(ms) when is_integer(ms) do
    DateTime.from_unix!(div(ms, 1000), :millisecond)
    |> DateTime.truncate(:second)
  end

  defp ms_to_datetime(ms) when is_binary(ms) do
    case Integer.parse(ms) do
      {n, _} -> ms_to_datetime(n)
      :error -> nil
    end
  end

  defp api_jwt do
    with :ok <- assert_configured(),
         {:ok, token, _} <- build_jwt() do
      {:ok, token}
    end
  end

  defp build_jwt do
    now = System.system_time(:second)

    claims = %{
      "iss" => issuer_id(),
      "iat" => now,
      "exp" => now + 3000,
      "aud" => "appstoreconnect-v1",
      "bid" => bundle_id()
    }

    signer =
      Joken.Signer.create(
        "ES256",
        %{"pem" => private_key_pem()},
        %{"kid" => key_id(), "typ" => "JWT"}
      )

    Joken.generate_and_sign(%{}, claims, signer)
  end

  defp assert_configured do
    if configured?(), do: :ok, else: {:error, :apple_not_configured}
  end

  defp app_config(key) do
    Application.get_env(:bico, key)
    |> case do
      v when is_binary(v) ->
        trimmed = String.trim(v)
        if trimmed == "", do: nil, else: trimmed

      _ ->
        nil
    end
  end
end
