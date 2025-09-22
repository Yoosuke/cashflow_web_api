defmodule CashFlowApi.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Start the Telemetry supervisor
      CashFlowApiWeb.Telemetry,
      # Start the Ecto repository
      CashFlowApi.Repo,
      # Start the PubSub system
      {Phoenix.PubSub, name: CashFlowApi.PubSub},
      # Start Finch (HTTP client)
      {Finch, name: CashFlowApi.Finch, pools: %{default: [size: 10]}},
      # Start the Endpoint (http/https)
      CashFlowApiWeb.Endpoint,
      # Start Oban (job processor) - only in production
      # Uncomment when Oban is configured
      # {Oban, Application.fetch_env!(:cash_flow_api, Oban)},
      # Start Cache supervisor
      # Uncomment when cache is implemented
      # CashFlowApi.CacheSupervisor
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: CashFlowApi.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    CashFlowApiWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
