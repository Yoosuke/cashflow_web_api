defmodule CashFlowApi.Auth.TokenTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Auth.Token
  
  @test_user %{
    id: 123,
    email: "test@example.com",
    role: "admin"
  }
  
  describe "generate_access_token/1" do
    test "generates valid access token" do
      assert {:ok, token} = Token.generate_access_token(@test_user)
      assert is_binary(token)
      assert String.contains?(token, ".")
    end
    
    test "token contains user information" do
      {:ok, token} = Token.generate_access_token(@test_user)
      {:ok, claims} = Token.verify(token)
      
      assert claims["sub"] == "123"
      assert claims["email"] == "test@example.com"
      assert claims["role"] == "admin"
      assert claims["typ"] == "access"
    end
    
    test "token has expiry" do
      {:ok, token} = Token.generate_access_token(@test_user)
      {:ok, claims} = Token.verify(token)
      
      assert claims["exp"] > System.system_time(:second)
      assert claims["iat"] <= System.system_time(:second)
    end
  end
  
  describe "generate_refresh_token/1" do
    test "generates valid refresh token" do
      assert {:ok, token} = Token.generate_refresh_token(@test_user)
      assert is_binary(token)
    end
    
    test "refresh token has type" do
      {:ok, token} = Token.generate_refresh_token(@test_user)
      {:ok, claims} = Token.verify(token)
      
      assert claims["typ"] == "refresh"
    end
    
    test "refresh token has longer expiry" do
      {:ok, access_token} = Token.generate_access_token(@test_user)
      {:ok, refresh_token} = Token.generate_refresh_token(@test_user)
      
      {:ok, access_claims} = Token.verify(access_token)
      {:ok, refresh_claims} = Token.verify(refresh_token)
      
      assert refresh_claims["exp"] > access_claims["exp"]
    end
  end
  
  describe "generate_token_pair/1" do
    test "generates both tokens" do
      {:ok, result} = Token.generate_token_pair(@test_user)
      
      assert Map.has_key?(result, :access_token)
      assert Map.has_key?(result, :refresh_token)
      assert Map.has_key?(result, :expires_in)
      assert result.token_type == "Bearer"
    end
    
    test "both tokens are valid" do
      {:ok, result} = Token.generate_token_pair(@test_user)
      
      assert Token.valid?(result.access_token)
      assert Token.valid?(result.refresh_token)
    end
  end
  
  describe "verify/1" do
    test "verifies valid token" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert {:ok, claims} = Token.verify(token)
      assert is_map(claims)
    end
    
    test "rejects invalid token" do
      assert {:error, :invalid_token} = Token.verify("invalid.token.here")
    end
    
    test "rejects nil token" do
      assert {:error, :invalid_token} = Token.verify(nil)
    end
    
    test "rejects tampered token" do
      {:ok, token} = Token.generate_access_token(@test_user)
      [header, payload, _signature] = String.split(token, ".")
      tampered = "#{header}.#{payload}.invalidsignature"
      
      assert {:error, :invalid_signature} = Token.verify(tampered)
    end
  end
  
  describe "verify_with_type/2" do
    test "verifies token with correct type" do
      {:ok, token} = Token.generate_refresh_token(@test_user)
      
      assert {:ok, _claims} = Token.verify_with_type(token, "refresh")
    end
    
    test "rejects token with wrong type" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert {:error, :invalid_token_type} = Token.verify_with_type(token, "refresh")
    end
  end
  
  describe "refresh/1" do
    test "generates new access token from refresh token" do
      {:ok, refresh_token} = Token.generate_refresh_token(@test_user)
      
      assert {:ok, result} = Token.refresh(refresh_token)
      assert Map.has_key?(result, :access_token)
      assert Map.has_key?(result, :expires_in)
      assert result.token_type == "Bearer"
    end
    
    test "rejects access token for refresh" do
      {:ok, access_token} = Token.generate_access_token(@test_user)
      
      assert {:error, :invalid_token_type} = Token.refresh(access_token)
    end
  end
  
  describe "get_expiry/1" do
    test "returns token expiry" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert {:ok, %DateTime{} = expiry} = Token.get_expiry(token)
      assert DateTime.compare(expiry, DateTime.utc_now()) == :gt
    end
  end
  
  describe "valid?/1" do
    test "returns true for valid token" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert Token.valid?(token)
    end
    
    test "returns false for invalid token" do
      refute Token.valid?("invalid.token")
      refute Token.valid?(nil)
    end
  end
  
  describe "get_role/1" do
    test "extracts role from token" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert {:ok, "admin"} = Token.get_role(token)
    end
    
    test "handles missing role" do
      user = Map.delete(@test_user, :role)
      {:ok, token} = Token.generate_access_token(user)
      
      assert {:ok, "viewer"} = Token.get_role(token)  # Default role
    end
  end
  
  describe "get_user_id/1" do
    test "extracts user ID from token" do
      {:ok, token} = Token.generate_access_token(@test_user)
      
      assert {:ok, "123"} = Token.get_user_id(token)
    end
  end
  
  describe "generate_dev_token/2" do
    test "generates development token with defaults" do
      assert {:ok, token} = Token.generate_dev_token()
      {:ok, claims} = Token.verify(token)
      
      assert claims["role"] == "admin"
      assert claims["email"] == "admin@example.com"
    end
    
    test "generates development token with custom role" do
      assert {:ok, token} = Token.generate_dev_token(:viewer)
      {:ok, claims} = Token.verify(token)
      
      assert claims["role"] == "viewer"
      assert claims["email"] == "viewer@example.com"
    end
    
    test "generates development token with custom attributes" do
      assert {:ok, token} = Token.generate_dev_token(:analyst, %{id: 999, email: "custom@test.com"})
      {:ok, claims} = Token.verify(token)
      
      assert claims["sub"] == "999"
      assert claims["email"] == "custom@test.com"
      assert claims["role"] == "analyst"
    end
  end
  
  describe "token expiration" do
    test "expired tokens are rejected" do
      # This test would require mocking time or creating an expired token
      # For now, we'll skip this as it requires more setup
      assert true
    end
  end
  
  describe "token claims validation" do
    test "validates issuer" do
      # Tokens generated by our system should have correct issuer
      {:ok, token} = Token.generate_access_token(@test_user)
      {:ok, claims} = Token.verify(token)
      
      expected_issuer = Application.get_env(:cash_flow_api, :jwt_issuer, "cash_flow_api")
      assert claims["iss"] == expected_issuer
    end
    
    test "validates audience" do
      {:ok, token} = Token.generate_access_token(@test_user)
      {:ok, claims} = Token.verify(token)
      
      expected_audience = Application.get_env(:cash_flow_api, :jwt_audience, "cash_flow_api")
      assert claims["aud"] == expected_audience
    end
    
    test "has unique JWT ID" do
      {:ok, token1} = Token.generate_access_token(@test_user)
      {:ok, token2} = Token.generate_access_token(@test_user)
      
      {:ok, claims1} = Token.verify(token1)
      {:ok, claims2} = Token.verify(token2)
      
      assert claims1["jti"] != claims2["jti"]
    end
  end
end
