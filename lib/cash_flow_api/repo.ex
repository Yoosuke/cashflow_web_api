defmodule CashFlowApi.Repo do
  use Ecto.Repo,
    otp_app: :cash_flow_api,
    adapter: Ecto.Adapters.Postgres
end
