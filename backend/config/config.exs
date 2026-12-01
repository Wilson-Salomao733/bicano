# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :bico,
  ecto_repos: [Bico.Repo],
  generators: [timestamp_type: :utc_datetime, binary_id: true],
  skip_email_verification: false,
  # Acordos formais no chat (PIX de serviço). Desligado: monetização só via assinatura.
  service_contracts_enabled: false,
  # PSP/marketplace: use a licensed provider (see Bico.Payments). Legal choice is business — not enforced in code.
  psp_adapter: Bico.Payments.Adapters.Noop,
  # Taxa intermediada nos contratos (%). Edição só por config/ENV — o contratante não envia isso pela API.
  default_agreement_fee_percent: "5.0"

config :bico, Bico.Guardian, issuer: "bico"

# Configure the endpoint
config :bico, BicoWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: BicoWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Bico.PubSub,
  live_view: [signing_salt: "3jabvIEJ"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :bico, Bico.Mailer, adapter: Swoosh.Adapters.Local

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

config :swoosh, :api_client, false

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
