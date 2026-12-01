defmodule Bico.Payments.Asaas.Client do
  @moduledoc """
  Cliente HTTP do Asaas (API v3) — `Req` por baixo.

  Resolve a base URL conforme `:asaas_env` (`:sandbox` ou `:production`) e
  autentica via header `access_token` com a chave configurada em
  `:asaas_api_key`.

  Funções específicas (criar cobrança PIX, transferir etc.) vivem em
  `Bico.Payments.Asaas.{Customer, Charge, Transfer}`. Este módulo expõe
  somente o transporte: `get/2`, `post/3`, `delete/2`.

  Docs: https://docs.asaas.com/reference/api
  """

  require Logger

  @sandbox_base "https://sandbox.asaas.com/api/v3"
  @production_base "https://api.asaas.com/v3"

  @log_body_max 2_048
  @default_timeout_ms 15_000

  @typedoc "Erro normalizado: `{:asaas_http, status, message}` ou `{:asaas_req, term}`."
  @type error :: {:asaas_http, integer(), String.t()} | {:asaas_req, term()}

  @doc """
  Retorna a base URL atual (`sandbox` ou `production`) com base no app config.
  Use diretamente em testes para apontar para um endpoint local.
  """
  @spec base_url() :: String.t()
  def base_url do
    case Application.get_env(:bico, :asaas_env, :production) do
      :sandbox -> @sandbox_base
      _ -> @production_base
    end
  end

  @doc "API key configurada (string vazia se não configurada)."
  @spec api_key() :: String.t()
  def api_key do
    case Application.get_env(:bico, :asaas_api_key) do
      v when is_binary(v) -> String.trim(v)
      _ -> ""
    end
  end

  @doc """
  GET `path` (relativo à base). Query string opcional via `:params`.

  Retorna `{:ok, body_map}` em 2xx, ou `{:error, error()}`.
  """
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, error()}
  def get(path, opts \\ []) do
    request(:get, path, nil, opts)
  end

  @doc "POST `path` com corpo `body` (mapa codificado como JSON)."
  @spec post(String.t(), map(), keyword()) :: {:ok, map()} | {:error, error()}
  def post(path, body, opts \\ []) when is_map(body) do
    request(:post, path, body, opts)
  end

  @doc "DELETE `path`."
  @spec delete(String.t(), keyword()) :: {:ok, map()} | {:error, error()}
  def delete(path, opts \\ []) do
    request(:delete, path, nil, opts)
  end

  # ---- privados ----

  defp request(method, path, body, opts) do
    case api_key() do
      "" ->
        {:error, {:asaas_req, :asaas_api_key_missing}}

      key ->
        url = base_url() <> path
        params = Keyword.get(opts, :params)
        idem = Keyword.get(opts, :idempotency_key)

        req_opts =
          [
            url: url,
            method: method,
            headers: build_headers(key, idem),
            receive_timeout: Keyword.get(opts, :receive_timeout, @default_timeout_ms),
            connect_options: [timeout: Keyword.get(opts, :connect_timeout, @default_timeout_ms)]
          ]
          |> maybe_put(:params, params)
          |> maybe_put(:json, body)

        case Req.request(req_opts) do
          {:ok, %{status: status, body: body}} when status in 200..299 ->
            {:ok, normalize_body(body)}

          {:ok, %{status: status, body: body}} ->
            maybe_log(status, body)
            {:error, {:asaas_http, status, error_message(body)}}

          {:error, err} ->
            {:error, {:asaas_req, err}}
        end
    end
  end

  defp build_headers(key, idem) do
    base = [
      {"access_token", key},
      {"content-type", "application/json"},
      {"user-agent", "Bicano-Backend/1.0"}
    ]

    if is_binary(idem) and idem != "" do
      [{"idempotency-key", idem} | base]
    else
      base
    end
  end

  defp maybe_put(opts, _key, nil), do: opts
  defp maybe_put(opts, key, value), do: Keyword.put(opts, key, value)

  defp normalize_body(body) when is_map(body), do: body
  defp normalize_body(body) when is_binary(body), do: %{"_raw" => body}
  defp normalize_body(_), do: %{}

  defp error_message(body) when is_map(body) do
    errors =
      case body["errors"] do
        list when is_list(list) ->
          list
          |> Enum.map(fn
            %{"description" => d} when is_binary(d) -> d
            %{"code" => c} -> "code=#{c}"
            other -> inspect(other)
          end)
          |> Enum.reject(&(&1 in [nil, ""]))

        _ ->
          []
      end

    case errors do
      [] ->
        body
        |> Map.take(["message", "error", "status"])
        |> inspect()

      list ->
        Enum.join(list, " | ")
    end
  end

  defp error_message(body) when is_binary(body), do: body
  defp error_message(_), do: "http_error"

  defp maybe_log(status, body) when is_integer(status) and status >= 500 do
    snippet =
      body
      |> inspect(limit: :infinity, printable_limit: 500)
      |> String.slice(0, @log_body_max)

    Logger.warning("Asaas HTTP #{status} body (trunc): #{snippet}")
  end

  defp maybe_log(_, _), do: :ok
end
