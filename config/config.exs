# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :cash_flow_api,
  ecto_repos: [CashFlowApi.Repo],
  generators: [binary_id: true]

# Configures the endpoint
config :cash_flow_api, CashFlowApiWeb.Endpoint,
  url: [host: "localhost"],
  render_errors: [
    formats: [json: CashFlowApiWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: CashFlowApi.PubSub,
  live_view: [signing_salt: "zKsHDWxB"]

# Configure Ecto
config :cash_flow_api, CashFlowApi.Repo,
  migration_primary_key: [type: :uuid],
  migration_timestamps: [type: :utc_datetime_usec]

# Configures Elixir's Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :user_id, :trace_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Configure time zones
config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase
config :cash_flow_api, :default_timezone, "Asia/Tokyo"

# Configure Money
config :money,
  default_currency: :JPY,
  separator: ",",
  delimiter: ".",
  symbol: true,
  symbol_on_right: false,
  symbol_space: false

# Configure Oban (Background Jobs)
config :cash_flow_api, Oban,
  repo: CashFlowApi.Repo,
  plugins: [
    Oban.Plugins.Pruner,
    {Oban.Plugins.Cron,
     crontab: [
       # Daily analytics cache refresh
       {"0 2 * * *", CashFlowApi.Workers.RefreshAnalyticsCache}
     ]}
  ],
  queues: [default: 10, analytics: 5, reports: 3]

# Configure JWT
config :cash_flow_api,
  jwt_algorithm: "HS256",
  jwt_issuer: "cash_flow_api",
  jwt_audience: "cash_flow_api",
  jwt_ttl: 3600,  # 1 hour
  jwt_refresh_ttl: 2592000  # 30 days

config :joken,
  default_signer: [
    signer_alg: "HS256",
    key_octet_size: 32
  ]

# Configure CORS
config :cors_plug,
  origin: ["http://localhost:3000", "http://localhost:5173"],
  max_age: 86400,
  methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
