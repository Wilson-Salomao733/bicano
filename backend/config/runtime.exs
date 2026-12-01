import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/bico start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if config_env() != :test do
  if System.get_env("PHX_SERVER") do
    config :bico, BicoWeb.Endpoint, server: true
  end

  config :bico, BicoWeb.Endpoint, http: [port: String.to_integer(System.get_env("PORT", "4000"))]
end

case System.get_env("GOOGLE_CLIENT_ID") |> to_string() |> String.trim() do
  "" ->
    :ok

  gid ->
    config :bico, :google_client_id, gid
end

maps_key =
  [
    System.get_env("GOOGLE_MAPS_SERVER_API_KEY"),
    System.get_env("GOOGLE_GEOCODING_API_KEY"),
    System.get_env("GOOGLE_MAPS_API_KEY")
  ]
  |> Enum.map(&(&1 |> to_string() |> String.trim()))
  |> Enum.find(&(&1 != ""))

if maps_key do
  # Backend HTTP calls must use a server-side key (not iOS SDK restricted key).
  config :bico, :google_maps_api_key, maps_key
end

# --- Object storage (S3-compatível) para fotos de perfil ---
# `fly storage create --public` injeta AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY /
# AWS_REGION / AWS_ENDPOINT_URL_S3 / BUCKET_NAME. Só liga o upload quando presentes.
storage_access_key = System.get_env("AWS_ACCESS_KEY_ID", "") |> String.trim()
storage_secret = System.get_env("AWS_SECRET_ACCESS_KEY", "") |> String.trim()
storage_bucket = System.get_env("BUCKET_NAME", "") |> String.trim()

if storage_access_key != "" and storage_secret != "" and storage_bucket != "" do
  storage_endpoint =
    case System.get_env("AWS_ENDPOINT_URL_S3", "") |> String.trim() do
      "" -> "https://fly.storage.tigris.dev"
      v -> v
    end

  storage_public_base =
    case System.get_env("TIGRIS_PUBLIC_BASE_URL", "") |> String.trim() do
      "" -> "https://#{storage_bucket}.t3.tigrisfiles.io"
      v -> String.trim_trailing(v, "/")
    end

  config :bico, Bico.Storage,
    access_key_id: storage_access_key,
    secret_access_key: storage_secret,
    bucket: storage_bucket,
    region: System.get_env("AWS_REGION", "auto") |> String.trim(),
    endpoint: storage_endpoint,
    public_base_url: storage_public_base
end

skip_ev =
  System.get_env("BICO_SKIP_EMAIL_VERIFICATION", "")
  |> String.trim()
  |> String.downcase()

if skip_ev in ~w(1 true yes) do
  config :bico, :skip_email_verification, true
end

psp_adapter =
  if config_env() == :test do
    Bico.Payments.Adapters.Noop
  else
    case System.get_env("PSP_ADAPTER", "") |> String.trim() |> String.downcase() do
      "asaas" -> Bico.Payments.Adapters.Asaas
      _ -> Bico.Payments.Adapters.Noop
    end
  end

config :bico, :psp_adapter, psp_adapter

# --- Asaas (PSP brasileiro: PIX in + PIX out para chaves externas) ---
asaas_api_key =
  System.get_env("ASAAS_API_KEY", "")
  |> String.trim()
  |> String.replace(~r/[\r\n\t]+/, "")

if asaas_api_key != "" do
  config :bico, :asaas_api_key, asaas_api_key
end

# Ambiente: explícito por ASAAS_ENV (sandbox|production) ou autodetectado pelo prefixo da chave ($aact_hmlg_... = sandbox).
asaas_env =
  case System.get_env("ASAAS_ENV", "") |> String.trim() |> String.downcase() do
    "production" -> :production
    "prod" -> :production
    "sandbox" -> :sandbox
    "homologation" -> :sandbox
    "hmlg" -> :sandbox
    "" -> if String.starts_with?(asaas_api_key, "$aact_hmlg_"), do: :sandbox, else: :production
  end

config :bico, :asaas_env, asaas_env

case System.get_env("ASAAS_WEBHOOK_TOKEN", "") |> String.trim() do
  "" -> :ok
  token -> config :bico, :asaas_webhook_token, token
end

# Token específico para a tela "Validação de saque via Webhook" do Asaas.
# Se vazio, o controller de payout cai no ASAAS_WEBHOOK_TOKEN — útil quando
# você reusa o mesmo segredo nas duas configurações no painel.
case System.get_env("ASAAS_PAYOUT_WEBHOOK_TOKEN", "") |> String.trim() do
  "" -> :ok
  token -> config :bico, :asaas_payout_webhook_token, token
end

# Repasse automático (POST /transfers) ao prestador. Padrão: DESLIGADO até validarmos o fluxo no sandbox.
case System.get_env("ASAAS_SKIP_PAYOUT", "") |> String.trim() |> String.downcase() do
  v when v in ~w(0 false no off) -> config :bico, :asaas_skip_payout, false
  _ -> config :bico, :asaas_skip_payout, true
end

# --- Apple App Store Server API (assinaturas iOS / IAP) ---
apple_issuer_id = System.get_env("APPLE_ISSUER_ID", "") |> String.trim()
apple_key_id = System.get_env("APPLE_KEY_ID", "") |> String.trim()
apple_private_key = System.get_env("APPLE_PRIVATE_KEY", "") |> String.trim()

apple_bundle_id =
  case System.get_env("APPLE_BUNDLE_ID", "") |> String.trim() do
    "" -> "br.net.bicano"
    bid -> bid
  end

if apple_issuer_id != "" and apple_key_id != "" and apple_private_key != "" do
  config :bico, :apple_issuer_id, apple_issuer_id
  config :bico, :apple_key_id, apple_key_id
  config :bico, :apple_private_key, apple_private_key
  config :bico, :apple_bundle_id, apple_bundle_id
end

psp_webhook_secret = System.get_env("PSP_WEBHOOK_SECRET", "") |> String.trim()

if psp_webhook_secret != "" do
  config :bico, :psp_webhook_secret, psp_webhook_secret
end

case System.get_env("BICO_DEFAULT_AGREEMENT_FEE_PERCENT", "") |> to_string() |> String.trim() do
  "" ->
    :ok

  pct ->
    config :bico, :default_agreement_fee_percent, pct
end

# SMTP: sem credenciais completas sobrescreve o dev.exs (Gmail órfão) e usa inbox local — evita 500 no /auth/register ao enviar verificação.
if config_env() != :test do
  smtp_host = System.get_env("SMTP_HOST", "") |> String.trim()
  smtp_user = System.get_env("SMTP_USERNAME", "") |> String.trim()
  smtp_pass = System.get_env("SMTP_PASSWORD", "") |> String.trim()
  smtp_ready = smtp_host != "" && smtp_user != "" && smtp_pass != ""

  cond do
    smtp_ready ->
      smtp_tls =
        case System.get_env("SMTP_TLS_MODE", "if_available") do
          "never" -> :never
          "always" -> :always
          _ -> :if_available
        end

      smtp_tls_options =
        case System.get_env("SMTP_TLS_VERIFY", "none") |> String.trim() |> String.downcase() do
          "strict" -> [verify: :verify_peer]
          _ -> [verify: :verify_none]
        end

      config :bico, Bico.Mailer,
        adapter: Swoosh.Adapters.SMTP,
        relay: smtp_host,
        username: smtp_user,
        password: smtp_pass,
        port: String.to_integer(System.get_env("SMTP_PORT", "587")),
        ssl: System.get_env("SMTP_SSL", "false") in ~w(1 true TRUE yes YES),
        tls: smtp_tls,
        tls_options: smtp_tls_options,
        auth: :always,
        retries: 2,
        no_mx_lookups: false

    config_env() == :prod ->
      raise """
      Configure SMTP_HOST, SMTP_USERNAME e SMTP_PASSWORD (ou um adapter Swoosh suportado) para enviar e-mail em produção.
      """

    true ->
      config :bico, Bico.Mailer, adapter: Swoosh.Adapters.Local
  end
end

if config_env() == :prod do
  guardian_secret =
    System.get_env("GUARDIAN_SECRET_KEY") ||
      raise """
      environment variable GUARDIAN_SECRET_KEY is missing (use mix phx.gen.secret).
      """

  config :bico, Bico.Guardian, secret_key: guardian_secret

  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :bico, Bico.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"

  config :bico, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  port = String.to_integer(System.get_env("PORT", "4000"))

  config :bico, BicoWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Fly proxy usa IPv4 em 0.0.0.0:PORT
      ip: {0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :bico, BicoWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :bico, BicoWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # In production you need to configure the mailer to use a different adapter.
  # Here is an example configuration for Mailgun:
  #
  #     config :bico, Bico.Mailer,
  #       adapter: Swoosh.Adapters.Mailgun,
  #       api_key: System.get_env("MAILGUN_API_KEY"),
  #       domain: System.get_env("MAILGUN_DOMAIN")
  #
  # Most non-SMTP adapters require an API client. Swoosh supports Req, Hackney,
  # and Finch out-of-the-box. This configuration is typically done at
  # compile-time in your config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://hexdocs.pm/swoosh/Swoosh.html#module-installation for details.
end
