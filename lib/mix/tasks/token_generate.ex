defmodule Mix.Tasks.Token.Generate do
  @moduledoc """
  開発/テスト用のJWTトークンを生成するタスク。
  
  ## 使用例
  
      # デフォルト（admin役割）
      mix token.generate
      
      # 特定の役割
      mix token.generate --role viewer
      mix token.generate --role analyst
      
      # カスタムユーザー情報
      mix token.generate --role admin --id 123 --email admin@example.com
      
      # 有効期限を指定（秒）
      mix token.generate --ttl 86400
      
      # リフレッシュトークンも生成
      mix token.generate --with-refresh
      
      # 全役割分を一度に生成
      mix token.generate --all-roles
  """
  use Mix.Task
  
  alias CashFlowApi.Auth.Token
  
  @shortdoc "Generate a JWT token for development/testing"
  
  @switches [
    role: :string,
    id: :integer,
    email: :string,
    ttl: :integer,
    with_refresh: :boolean,
    all_roles: :boolean
  ]
  
  @aliases [
    r: :role,
    i: :id,
    e: :email,
    t: :ttl
  ]
  
  @impl Mix.Task
  def run(args) do
    # アプリケーションを起動
    Mix.Task.run("app.start")
    
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    
    if opts[:all_roles] do
      generate_all_roles()
    else
      generate_single_token(opts)
    end
  end
  
  defp generate_single_token(opts) do
    role = String.to_atom(opts[:role] || "admin")
    user = build_user(role, opts)
    
    IO.puts("\n" <> IO.ANSI.cyan() <> "Generating token for:" <> IO.ANSI.reset())
    IO.puts("  Role:  #{IO.ANSI.yellow()}#{role}#{IO.ANSI.reset()}")
    IO.puts("  ID:    #{user.id}")
    IO.puts("  Email: #{user.email}")
    
    case Token.generate_access_token(user) do
      {:ok, access_token} ->
        IO.puts("\n" <> IO.ANSI.green() <> "Access Token:" <> IO.ANSI.reset())
        IO.puts(format_token(access_token))
        
        if opts[:with_refresh] do
          case Token.generate_refresh_token(user) do
            {:ok, refresh_token} ->
              IO.puts("\n" <> IO.ANSI.green() <> "Refresh Token:" <> IO.ANSI.reset())
              IO.puts(format_token(refresh_token))
            
            {:error, reason} ->
              IO.puts("\n" <> IO.ANSI.red() <> "Failed to generate refresh token: #{inspect(reason)}" <> IO.ANSI.reset())
          end
        end
        
        # cURLコマンドの例を表示
        show_curl_example(access_token)
        
        # トークン情報を表示
        show_token_info(access_token)
      
      {:error, reason} ->
        IO.puts("\n" <> IO.ANSI.red() <> "Failed to generate token: #{inspect(reason)}" <> IO.ANSI.reset())
        System.halt(1)
    end
  end
  
  defp generate_all_roles() do
    roles = [:owner, :admin, :analyst, :viewer]
    
    IO.puts("\n" <> IO.ANSI.cyan() <> "Generating tokens for all roles..." <> IO.ANSI.reset())
    IO.puts(String.duplicate("=", 80))
    
    Enum.each(roles, fn role ->
      user = build_user(role, [])
      
      case Token.generate_access_token(user) do
        {:ok, token} ->
          IO.puts("\n" <> IO.ANSI.yellow() <> "#{String.upcase(to_string(role))}" <> IO.ANSI.reset())
          IO.puts(format_token(token))
        
        {:error, reason} ->
          IO.puts("\n" <> IO.ANSI.red() <> "Failed for #{role}: #{inspect(reason)}" <> IO.ANSI.reset())
      end
    end)
    
    IO.puts("\n" <> String.duplicate("=", 80))
  end
  
  defp build_user(role, opts) do
    %{
      id: opts[:id] || generate_id(role),
      email: opts[:email] || "#{role}@example.com",
      role: to_string(role)
    }
  end
  
  defp generate_id(:owner), do: 1
  defp generate_id(:admin), do: 2
  defp generate_id(:analyst), do: 3
  defp generate_id(:viewer), do: 4
  defp generate_id(_), do: :rand.uniform(1000)
  
  defp format_token(token) do
    # トークンを見やすく改行
    token
    |> String.split(".")
    |> Enum.join(".\n  ")
    |> then(fn formatted -> "  " <> formatted end)
  end
  
  defp show_curl_example(token) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "Example cURL command:" <> IO.ANSI.reset())
    IO.puts("""
    curl -H "Authorization: Bearer #{token}" \\
         http://localhost:4000/api/v1/projects
    """)
  end
  
  defp show_token_info(token) do
    case Token.verify(token) do
      {:ok, claims} ->
        IO.puts("\n" <> IO.ANSI.cyan() <> "Token claims:" <> IO.ANSI.reset())
        
        claims
        |> Enum.sort_by(fn {k, _} -> k end)
        |> Enum.each(fn {key, value} ->
          formatted_value = 
            case key do
              "exp" -> "#{value} (#{DateTime.from_unix!(value)})"
              "iat" -> "#{value} (#{DateTime.from_unix!(value)})"
              "nbf" -> "#{value} (#{DateTime.from_unix!(value)})"
              _ -> inspect(value)
            end
          
          IO.puts("  #{String.pad_trailing(key, 10)} #{formatted_value}")
        end)
        
        case Token.get_expiry(token) do
          {:ok, expiry} ->
            now = DateTime.utc_now()
            diff = DateTime.diff(expiry, now)
            
            if diff > 0 do
              IO.puts("\n" <> IO.ANSI.green() <> "Token expires in #{format_duration(diff)}" <> IO.ANSI.reset())
            else
              IO.puts("\n" <> IO.ANSI.red() <> "Token expired #{format_duration(-diff)} ago" <> IO.ANSI.reset())
            end
          
          _ -> nil
        end
      
      {:error, reason} ->
        IO.puts("\n" <> IO.ANSI.red() <> "Token validation failed: #{inspect(reason)}" <> IO.ANSI.reset())
    end
  end
  
  defp format_duration(seconds) when seconds < 60 do
    "#{seconds} seconds"
  end
  defp format_duration(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    "#{minutes} minutes"
  end
  defp format_duration(seconds) do
    hours = div(seconds, 3600)
    "#{hours} hours"
  end
end
