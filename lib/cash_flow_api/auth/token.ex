defmodule CashFlowApi.Auth.Token do
  @moduledoc """
  JWTトークンの生成と検証。
  
  ## 使用例
  
      iex> {:ok, token} = Token.generate(%{id: 123, role: "admin"})
      iex> {:ok, claims} = Token.verify(token)
      %{"sub" => "123", "role" => "admin", ...}
  """
  
  require Logger
  
  @type claims :: map()
  @type token :: String.t()
  @type user :: map()
  
  # トークンの有効期限（デフォルト）
  @access_token_ttl 3600         # 1時間
  @refresh_token_ttl 86400 * 30  # 30日
  
  @doc """
  アクセストークンを生成する。
  
  ## 例
  
      iex> Token.generate_access_token(%{id: 123, email: "user@example.com", role: "admin"})
      {:ok, "eyJ..."}
  """
  @spec generate_access_token(user()) :: {:ok, token()} | {:error, term()}
  def generate_access_token(user) when is_map(user) do
    claims = build_claims(user, @access_token_ttl)
    generate_token(claims)
  end
  
  @doc """
  リフレッシュトークンを生成する。
  
  ## 例
  
      iex> Token.generate_refresh_token(%{id: 123, email: "user@example.com"})
      {:ok, "eyJ..."}
  """
  @spec generate_refresh_token(user()) :: {:ok, token()} | {:error, term()}
  def generate_refresh_token(user) when is_map(user) do
    claims = 
      user
      |> build_claims(@refresh_token_ttl)
      |> Map.put("typ", "refresh")
    
    generate_token(claims)
  end
  
  @doc """
  トークンペアを生成する（アクセス + リフレッシュ）。
  
  ## 例
  
      iex> Token.generate_token_pair(%{id: 123, email: "user@example.com", role: "admin"})
      {:ok, %{access_token: "eyJ...", refresh_token: "eyJ..."}}
  """
  @spec generate_token_pair(user()) :: {:ok, map()} | {:error, term()}
  def generate_token_pair(user) when is_map(user) do
    with {:ok, access_token} <- generate_access_token(user),
         {:ok, refresh_token} <- generate_refresh_token(user) do
      {:ok, %{
        access_token: access_token,
        refresh_token: refresh_token,
        expires_in: @access_token_ttl,
        token_type: "Bearer"
      }}
    end
  end
  
  @doc """
  トークンを検証する。
  
  ## 例
  
      iex> Token.verify(token)
      {:ok, %{"sub" => "123", "role" => "admin", ...}}
      
      iex> Token.verify(expired_token)
      {:error, :token_expired}
  """
  @spec verify(token()) :: {:ok, claims()} | {:error, atom() | term()}
  def verify(token) when is_binary(token) do
    signer = get_signer()
    
    case Joken.verify_and_validate(%{}, token, signer) do
      {:ok, claims} ->
        validate_claims(claims)
        
      {:error, [message: "Invalid signature", claim: _]} ->
        {:error, :invalid_signature}
        
      {:error, [message: "Invalid token", claim: "exp", claim_val: _]} ->
        {:error, :token_expired}
        
      {:error, reason} ->
        Logger.warning("Token verification failed: #{inspect(reason)}")
        {:error, :invalid_token}
    end
  end
  def verify(_), do: {:error, :invalid_token}
  
  @doc """
  トークンを検証し、特定のタイプであることを確認する。
  
  ## 例
  
      iex> Token.verify_with_type(refresh_token, "refresh")
      {:ok, claims}
  """
  @spec verify_with_type(token(), String.t()) :: {:ok, claims()} | {:error, atom()}
  def verify_with_type(token, expected_type) do
    with {:ok, claims} <- verify(token) do
      if Map.get(claims, "typ") == expected_type do
        {:ok, claims}
      else
        {:error, :invalid_token_type}
      end
    end
  end
  
  @doc """
  リフレッシュトークンを使って新しいアクセストークンを生成する。
  
  ## 例
  
      iex> Token.refresh(refresh_token)
      {:ok, %{access_token: "eyJ...", expires_in: 3600}}
  """
  @spec refresh(token()) :: {:ok, map()} | {:error, atom()}
  def refresh(refresh_token) do
    with {:ok, claims} <- verify_with_type(refresh_token, "refresh"),
         user <- extract_user_from_claims(claims),
         {:ok, access_token} <- generate_access_token(user) do
      {:ok, %{
        access_token: access_token,
        expires_in: @access_token_ttl,
        token_type: "Bearer"
      }}
    end
  end
  
  @doc """
  トークンの有効期限を取得する。
  
  ## 例
  
      iex> Token.get_expiry(token)
      {:ok, ~U[2025-01-01 12:00:00Z]}
  """
  @spec get_expiry(token()) :: {:ok, DateTime.t()} | {:error, atom()}
  def get_expiry(token) do
    with {:ok, claims} <- verify(token),
         exp when not is_nil(exp) <- Map.get(claims, "exp") do
      {:ok, DateTime.from_unix!(exp)}
    else
      nil -> {:error, :no_expiry}
      error -> error
    end
  end
  
  @doc """
  トークンが有効期限内かチェックする。
  
  ## 例
  
      iex> Token.valid?(token)
      true
  """
  @spec valid?(token()) :: boolean()
  def valid?(token) do
    case verify(token) do
      {:ok, _} -> true
      _ -> false
    end
  end
  
  @doc """
  トークンから役割を取得する。
  
  ## 例
  
      iex> Token.get_role(token)
      {:ok, "admin"}
  """
  @spec get_role(token()) :: {:ok, String.t()} | {:error, atom()}
  def get_role(token) do
    with {:ok, claims} <- verify(token) do
      case Map.get(claims, "role") do
        nil -> {:error, :no_role}
        role -> {:ok, role}
      end
    end
  end
  
  @doc """
  トークンからユーザーIDを取得する。
  
  ## 例
  
      iex> Token.get_user_id(token)
      {:ok, "123"}
  """
  @spec get_user_id(token()) :: {:ok, String.t()} | {:error, atom()}
  def get_user_id(token) do
    with {:ok, claims} <- verify(token) do
      case Map.get(claims, "sub") do
        nil -> {:error, :no_subject}
        sub -> {:ok, sub}
      end
    end
  end
  
  # プライベート関数
  
  defp generate_token(claims) do
    signer = get_signer()
    token_config = %{}
    
    case Joken.generate_and_sign(token_config, claims, signer) do
      {:ok, token, _claims} -> {:ok, token}
      {:error, reason} -> {:error, reason}
    end
  end
  
  defp build_claims(user, ttl) do
    now = System.system_time(:second)
    
    %{
      # 標準クレーム
      "iss" => get_issuer(),
      "sub" => to_string(Map.get(user, :id) || Map.get(user, "id")),
      "aud" => get_audience(),
      "exp" => now + ttl,
      "iat" => now,
      "nbf" => now,
      "jti" => generate_jti(),
      
      # カスタムクレーム
      "role" => to_string(Map.get(user, :role) || Map.get(user, "role") || "viewer"),
      "email" => Map.get(user, :email) || Map.get(user, "email"),
      "typ" => "access"
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end
  
  defp validate_claims(claims) do
    now = System.system_time(:second)
    
    cond do
      # 有効期限チェック
      Map.get(claims, "exp", now + 1) < now ->
        {:error, :token_expired}
      
      # 有効開始時刻チェック
      Map.get(claims, "nbf", 0) > now ->
        {:error, :token_not_yet_valid}
      
      # 発行者チェック
      Map.get(claims, "iss") != get_issuer() ->
        {:error, :invalid_issuer}
      
      # 対象者チェック（設定されている場合）
      not valid_audience?(Map.get(claims, "aud")) ->
        {:error, :invalid_audience}
      
      true ->
        {:ok, claims}
    end
  end
  
  defp extract_user_from_claims(claims) do
    %{
      id: Map.get(claims, "sub"),
      email: Map.get(claims, "email"),
      role: Map.get(claims, "role")
    }
  end
  
  defp get_signer() do
    algorithm = get_algorithm()
    secret = get_secret()
    Joken.Signer.create(algorithm, secret)
  end
  
  defp get_algorithm() do
    Application.get_env(:cash_flow_api, :jwt_algorithm, "HS256")
  end
  
  defp get_secret() do
    Application.get_env(:cash_flow_api, :jwt_secret) ||
      raise "JWT secret not configured. Set :cash_flow_api, :jwt_secret in config."
  end
  
  defp get_issuer() do
    Application.get_env(:cash_flow_api, :jwt_issuer, "cash_flow_api")
  end
  
  defp get_audience() do
    Application.get_env(:cash_flow_api, :jwt_audience, "cash_flow_api")
  end
  
  defp valid_audience?(nil), do: true
  defp valid_audience?(aud) when is_list(aud) do
    expected = get_audience()
    Enum.member?(aud, expected)
  end
  defp valid_audience?(aud) do
    aud == get_audience()
  end
  
  defp generate_jti() do
    # JWT ID (unique identifier for the token)
    Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
  end
  
  @doc """
  開発/テスト用のトークンを生成する。
  
  ## 例
  
      iex> Token.generate_dev_token(:admin)
      {:ok, "eyJ..."}
      
      iex> Token.generate_dev_token(:viewer, %{id: 999})
      {:ok, "eyJ..."}
  """
  @spec generate_dev_token(atom(), map()) :: {:ok, token()} | {:error, term()}
  def generate_dev_token(role \\ :admin, attrs \\ %{}) when is_atom(role) do
    user = 
      %{
        id: Map.get(attrs, :id, 1),
        email: Map.get(attrs, :email, "#{role}@example.com"),
        role: to_string(role)
      }
      |> Map.merge(attrs)
    
    generate_access_token(user)
  end
end
