import Config

# Configure your database
config :cash_flow_api, CashFlowApi.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "cash_flow_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# For development, we disable any cache and enable
# debugging and code reloading.
#
# The watchers configuration can be used to run external
# watchers to your application.
config :cash_flow_api, CashFlowApiWeb.Endpoint,
  # Binding to loopback ipv4 address prevents access from other machines.
  # Change to `ip: {0, 0, 0, 0}` to allow access from other machines.
  http: [ip: {127, 0, 0, 1}, port: 4000],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "VzxQxm7RyVj9+YXkVdMa1usvkHcCB/FK1lMTdeKH8USzw9IhQbsWGJpD7TeE9OqJ",
  watchers: []

# Watch static and templates for browser reloading.
config :cash_flow_api, CashFlowApiWeb.Endpoint,
  live_reload: [
    patterns: [
      ~r"priv/static/.*(js|css|png|jpeg|jpg|gif|svg)$",
      ~r"priv/gettext/.*(po)$",
      ~r"lib/cash_flow_api_web/(controllers|live|components)/.*(ex|heex)$"
    ]
  ]

# Enable dev routes for dashboard and mailbox
config :cash_flow_api, dev_routes: true

# Do not include metadata nor timestamps in development logs
config :logger, :console, format: "[$level] $message\n"

# Set a higher stacktrace during development. Avoid configuring such
# in production as building large stacktraces may be expensive.
config :phoenix, :stacktrace_depth, 20

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

# JWT configuration for development
# In production, use environment variables or secure key management
config :cash_flow_api,
  jwt_secret: "dev_secret_key_must_be_at_least_32_characters_long_for_security!!"

# Include HEEx debug annotations as HTML comments in rendered markup
config :phoenix_live_view, :debug_heex_annotations, true

# Development specific configurations
config :cash_flow_api,
  env: :dev,
  jwt_secret: "dev-secret-key-at-least-32-characters-long",
  time_value_per_hour: 5000,
  cache_ttl: 3600

# Configure OpenAPI Spec for development
config :open_api_spex, :cache_adapter, OpenApiSpex.Plug.NoneCache

# Disable Oban in dev/test for easier debugging (enable when needed)
config :cash_flow_api, Oban, testing: :inline

# Disable OpenTelemetry in development
config :opentelemetry,
  traces_exporter: :none,
  processors: []
