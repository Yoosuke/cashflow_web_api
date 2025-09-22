defmodule CashFlowApiWeb.Plugs.RequestContext do
  @moduledoc """
  リクエストコンテキストを設定するプラグ。
  request_id、trace_id、相関IDをLoggerのメタデータに設定。
  """
  import Plug.Conn
  require Logger

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    request_id = get_request_id(conn)
    trace_id = get_trace_id(conn)
    
    # Loggerメタデータに設定
    Logger.metadata(
      request_id: request_id,
      trace_id: trace_id,
      method: conn.method,
      path: conn.request_path
    )
    
    conn
    |> put_resp_header("x-request-id", request_id)
    |> put_resp_header("x-trace-id", trace_id)
    |> assign(:request_id, request_id)
    |> assign(:trace_id, trace_id)
  end
  
  defp get_request_id(conn) do
    case get_req_header(conn, "x-request-id") do
      [id | _] -> id
      [] -> generate_id()
    end
  end
  
  defp get_trace_id(conn) do
    case get_req_header(conn, "x-trace-id") do
      [id | _] -> id
      [] -> generate_id()
    end
  end
  
  defp generate_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end
end
