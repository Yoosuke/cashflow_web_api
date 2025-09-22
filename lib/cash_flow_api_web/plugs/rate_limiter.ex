defmodule CashFlowApiWeb.Plugs.RateLimiter do
  @moduledoc """
  レート制限プラグ。
  IPアドレスまたはユーザーIDベースでリクエストレートを制限。
  """
  import Plug.Conn
  require Logger
  
  @behaviour Plug
  
  @default_limit_per_minute 60
  @default_limit_per_hour 1000
  
  @impl true
  def init(opts) do
    opts
  end
  
  @impl true
  def call(conn, opts) do
    key = rate_limit_key(conn)
    limit_per_minute = opts[:per_minute] || config(:rate_limit_per_minute, @default_limit_per_minute)
    limit_per_hour = opts[:per_hour] || config(:rate_limit_per_hour, @default_limit_per_hour)
    
    with :ok <- check_rate_minute(key, limit_per_minute),
         :ok <- check_rate_hour(key, limit_per_hour) do
      conn
      |> put_resp_header("x-ratelimit-limit-minute", to_string(limit_per_minute))
      |> put_resp_header("x-ratelimit-limit-hour", to_string(limit_per_hour))
    else
      {:error, :rate_limited, remaining_seconds} ->
        Logger.warning("Rate limit exceeded for #{key}")
        
        conn
        |> put_status(429)
        |> put_resp_header("retry-after", to_string(remaining_seconds))
        |> Phoenix.Controller.put_view(json: CashFlowApiWeb.ErrorJSON)
        |> Phoenix.Controller.render(:error,
          status: 429,
          message: "Too many requests",
          details: "Rate limit exceeded. Please try again later."
        )
        |> halt()
    end
  end
  
  defp rate_limit_key(conn) do
    # ユーザーIDがあればそれを使用、なければIPアドレス
    case conn.assigns[:user_id] do
      nil -> 
        ip = get_peer_ip(conn)
        "rate_limit:ip:#{inspect(ip)}"
      user_id -> 
        "rate_limit:user:#{user_id}"
    end
  end
  
  defp get_peer_ip(conn) do
    # X-Forwarded-Forヘッダーがあればそれを使用（プロキシ経由の場合）
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] -> 
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()
      [] -> 
        conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end
  
  defp check_rate_minute(key, limit) do
    # TODO: 実際の実装では Redis や ETS を使用
    # 現在は開発用にスキップ
    if Application.get_env(:cash_flow_api, :env) == :dev do
      :ok
    else
      check_rate(key <> ":minute", limit, 60)
    end
  end
  
  defp check_rate_hour(key, limit) do
    # TODO: 実際の実装では Redis や ETS を使用
    # 現在は開発用にスキップ
    if Application.get_env(:cash_flow_api, :env) == :dev do
      :ok
    else
      check_rate(key <> ":hour", limit, 3600)
    end
  end
  
  defp check_rate(_key, _limit, _window_seconds) do
    # TODO: 実装
    # Redis/ETSでのカウンター管理
    # - KEYでカウンターを取得
    # - window_seconds内のリクエスト数をカウント
    # - limitを超えていれば {:error, :rate_limited, remaining_seconds}
    # - そうでなければカウンターをインクリメントして :ok
    :ok
  end
  
  defp config(key, default) do
    Application.get_env(:cash_flow_api, key, default)
  end
end
