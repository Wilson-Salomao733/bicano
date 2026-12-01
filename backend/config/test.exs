import Config

db_host = System.get_env("DATABASE_HOST", "localhost")

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :bico, Bico.Repo,
  username: "postgres",
  password: "postgres",
  hostname: db_host,
  port: String.to_integer(System.get_env("PGPORT") || "5432"),
  database: "bico_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :bico, BicoWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "+iAheCE71Tj0FWUroFJcmEZCzqs1lbFBJqhZ8JAlmSuEaSJ5yscsk3alKn8p2JHJ",
  server: false

# In test we don't send emails
config :bico, Bico.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

config :bico, Bico.Guardian, secret_key: "test_bico_guardian_secret_min_32_chars_long_ok_here!!"

config :bico,
  google_client_id: "test-google-client.apps.googleusercontent.com",
  google_maps_api_key: "",
  skip_email_verification: true,
  service_contracts_enabled: true
