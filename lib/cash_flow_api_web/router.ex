defmodule CashFlowApiWeb.Router do
  use CashFlowApiWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
    plug CashFlowApiWeb.Plugs.RequestContext
  end

  pipeline :authenticated do
    plug CashFlowApiWeb.Plugs.Auth
    plug CashFlowApiWeb.Plugs.RateLimiter
  end

  # Public routes
  scope "/api", CashFlowApiWeb do
    pipe_through :api

    # Health check
    get "/health", HealthController, :index
    
    # OpenAPI documentation
    get "/openapi", OpenApiController, :spec
  end

  # API v1 routes - authenticated
  scope "/api/v1", CashFlowApiWeb do
    pipe_through [:api, :authenticated]

    # Projects
    resources "/projects", ProjectController, except: [:new, :edit]
    
    # Fundings
    resources "/fundings", FundingController, except: [:new, :edit] do
      get "/repayment_schedule", FundingController, :repayment_schedule, as: :repayment_schedule
      post "/update_status", FundingController, :update_status, as: :update_status
    end
    get "/fundings/stats", FundingController, :stats
    
    # Expenses
    resources "/expenses", ExpenseController, except: [:new, :edit] do
      post "/allocations", ExpenseController, :create_allocations, as: :allocation
      get "/allocations", ExpenseController, :get_allocations, as: :get_allocations
    end
    get "/expenses/monthly_summary", ExpenseController, :monthly_summary
    get "/expenses/optimization", ExpenseController, :optimization_suggestions
    get "/expenses/expiring", ExpenseController, :expiring_contracts
    
    # Tools
    resources "/tools", ToolController, except: [:new, :edit]
    get "/tools/stats/by_category", ToolController, :by_category
    get "/tools/stats/total_cost", ToolController, :total_cost
    get "/tools/:id/roi", ToolController, :calculate_roi
    post "/tools/roi/batch", ToolController, :batch_roi
    
    # Analytics & Reports
    scope "/analytics" do
      get "/cash_flow/summary", AnalyticsController, :cash_flow_summary
      get "/kpis", AnalyticsController, :kpis
      get "/roi", AnalyticsController, :roi
      post "/simulations", SimulationController, :create
      get "/simulations/:id", SimulationController, :show
    end
    
    # Accounting
    resources "/transactions", TransactionController, except: [:new, :edit]
    get "/balances", BalanceController, :index
    get "/balances/:month", BalanceController, :show
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:cash_flow_api, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through [:fetch_session, :protect_from_forgery]

      live_dashboard "/dashboard", metrics: CashFlowApiWeb.Telemetry
    end
  end
end
