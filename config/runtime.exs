import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere.

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :cash_flow_api, CashFlowApi.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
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
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :cash_flow_api, CashFlowApiWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base

  # Configure JWT secret from environment
  jwt_secret =
    System.get_env("JWT_SECRET") ||
      raise """
      environment variable JWT_SECRET is missing.
      Generate a secure secret of at least 32 characters.
      """

  config :cash_flow_api,
    jwt_secret: jwt_secret,
    jwt_algorithm: System.get_env("JWT_ALGORITHM") || "HS256",
    jwt_ttl: String.to_integer(System.get_env("JWT_TTL") || "3600")

  # Configure Redis if available
  if redis_url = System.get_env("REDIS_URL") do
    config :cash_flow_api,
      redis_url: redis_url,
      cache_enabled: true
  end

  # Configure business logic parameters
  config :cash_flow_api,
    time_value_per_hour: String.to_integer(System.get_env("TIME_VALUE_PER_HOUR") || "5000"),
    default_tax_rate: String.to_float(System.get_env("DEFAULT_TAX_RATE") || "0.3"),
    cache_ttl: String.to_integer(System.get_env("CACHE_TTL") || "3600")

  # Configure CORS
  cors_origin = System.get_env("CORS_ORIGIN") || "http://localhost:3000"
  
  config :cors_plug,
    origin: String.split(cors_origin, ","),
    max_age: 86400,
    methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]

  # Configure OpenTelemetry (only in production)
  if otel_endpoint = System.get_env("OTEL_EXPORTER_OTLP_ENDPOINT") do
    config :opentelemetry, :processors,
      otel_batch_processor: %{
        exporter: {:opentelemetry_exporter, %{endpoints: [otel_endpoint]}}
      }
  end
end

# Common runtime configuration for all environments
config :cash_flow_api,
  env: config_env()

# Configure rate limiting
config :cash_flow_api,
  rate_limit_per_minute: String.to_integer(System.get_env("RATE_LIMIT_PER_MINUTE") || "60"),
  rate_limit_per_hour: String.to_integer(System.get_env("RATE_LIMIT_PER_HOUR") || "1000")
