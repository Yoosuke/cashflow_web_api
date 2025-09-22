import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :cash_flow_api, CashFlowApi.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "cash_flow_test#{System.get_env("MIX_TEST_PARTITION")}",
  port: 5434,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :cash_flow_api, CashFlowApiWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "H+N2lYK8WoJ/1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Test specific configurations
config :cash_flow_api,
  env: :test,
  jwt_secret: "test-secret-key-at-least-32-characters-long",
  time_value_per_hour: 5000,
  cache_ttl: 60

# Configure bcrypt for faster test runs
config :bcrypt_elixir, :log_rounds, 1

# Configure Oban for testing
config :cash_flow_api, Oban, testing: :inline

# Speed up tests by using lower complexity for password hashing
config :argon2_elixir,
  t_cost: 1,
  m_cost: 8
