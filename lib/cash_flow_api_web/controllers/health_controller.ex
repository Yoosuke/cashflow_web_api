defmodule CashFlowApiWeb.HealthController do
  @moduledoc """
  ヘルスチェック用コントローラー。
  サービスの稼働状態を返す。
  """
  use CashFlowApiWeb, :controller
  require Logger

  def index(conn, _params) do
    health_status = check_health()
    
    status_code = if health_status.status == "healthy", do: 200, else: 503
    
    conn
    |> put_status(status_code)
    |> json(health_status)
  end

  defp check_health do
    checks = %{
      database: check_database(),
      redis: check_redis(),
      memory: check_memory(),
      disk: check_disk()
    }
    
    overall_status = 
      if Enum.all?(checks, fn {_key, check} -> check.status == "healthy" end) do
        "healthy"
      else
        "unhealthy"
      end
    
    %{
      status: overall_status,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      version: Application.spec(:cash_flow_api, :vsn) |> to_string(),
      environment: Application.get_env(:cash_flow_api, :env),
      checks: checks
    }
  end

  defp check_database do
    try do
      # データベース接続をテスト
      Ecto.Adapters.SQL.query!(CashFlowApi.Repo, "SELECT 1", [])
      %{status: "healthy", message: "Database connection OK"}
    rescue
      error ->
        Logger.error("Database health check failed: #{inspect(error)}")
        %{status: "unhealthy", message: "Database connection failed"}
    end
  end

  defp check_redis do
    # Redis設定がある場合のみチェック
    case Application.get_env(:cash_flow_api, :redis_url) do
      nil ->
        %{status: "healthy", message: "Redis not configured"}
        
      _redis_url ->
        # TODO: Redis接続チェック実装
        # Redix.command(:redix, ["PING"])
        %{status: "healthy", message: "Redis connection OK (mock)"}
    end
  end

  defp check_memory do
    # Erlangのメモリ使用量をチェック
    memory = :erlang.memory()
    total = memory[:total]
    used = memory[:processes] + memory[:system]
    percentage = round(used / total * 100)
    
    status = if percentage < 90, do: "healthy", else: "warning"
    
    %{
      status: status,
      message: "Memory usage: #{percentage}%",
      details: %{
        total: total,
        used: used,
        percentage: percentage
      }
    }
  end

  defp check_disk do
    # ディスク使用量をチェック（Unix系のみ）
    case System.cmd("df", ["-h", "/"]) do
      {output, 0} ->
        # 出力をパース（簡易版）
        lines = String.split(output, "\n")
        disk_line = Enum.at(lines, 1, "")
        parts = String.split(disk_line, ~r/\s+/)
        usage = Enum.at(parts, 4, "0%")
        
        %{
          status: "healthy",
          message: "Disk usage: #{usage}",
          details: %{usage: usage}
        }
        
      _ ->
        %{status: "unknown", message: "Could not check disk usage"}
    end
  end
end
