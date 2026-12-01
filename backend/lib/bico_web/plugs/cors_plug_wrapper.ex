defmodule BicoWeb.CORSPlugWrapper do
  @moduledoc false

  # CORS options must be built at **request time**: `Plug.init/1` for endpoint plugs runs at
  # compile time, so `System.get_env("CORS_ORIGINS")` was previously frozen empty in Docker builds.

  @behaviour Plug

  @headers ["Authorization", "Content-Type", "Accept"]

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    CORSPlug.call(conn, cors_opts())
  end

  defp cors_opts do
    defaults = ["http://localhost:5173", "http://127.0.0.1:5173"]

    case cors_origins_from_env() do
      :any ->
        # Browsers reject Allow-Origin * together with Allow-Credentials true (cors_plug default).
        CORSPlug.init(origin: "*", headers: @headers, credentials: false)

      {:list, extra} ->
        CORSPlug.init(origin: defaults ++ extra, headers: @headers)
    end
  end

  defp cors_origins_from_env do
    case System.get_env("CORS_ORIGINS", "") |> String.trim() do
      "" ->
        {:list, []}

      "*" ->
        if allow_cors_wildcard?(), do: :any, else: {:list, []}

      origins ->
        parts =
          origins
          |> String.split(",", trim: true)
          |> Enum.filter(&(&1 != ""))

        if "*" in parts and allow_cors_wildcard?() do
          :any
        else
          {:list, Enum.reject(parts, &(&1 == "*"))}
        end
    end
  end

  defp allow_cors_wildcard? do
    # Releases do not load Mix — use MIX_ENV only (Docker dev uses MIX_ENV=dev).
    System.get_env("MIX_ENV", "prod") in ~w(dev test)
  end
end
