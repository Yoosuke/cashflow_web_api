defmodule CashFlowApi.Auth.Policy do
  @moduledoc """
  RBAC（Role-Based Access Control）による認可制御。
  
  役割：
  - owner: 全権限
  - admin: CRUD全許可
  - analyst: 読取 + 分析/シミュレーション実行、限定的作成
  - viewer: 読取専用
  
  ## 使用例
  
      iex> Policy.can?(%{role: "admin"}, :update, :project)
      true
      
      iex> Policy.can?(%{role: "viewer"}, :delete, :project)
      false
  """
  
  @type actor :: map() | nil
  @type action :: atom() | String.t()
  @type resource :: atom() | String.t() | map()
  @type role :: :owner | :admin | :analyst | :viewer
  
  # 役割の階層定義（上位は下位の権限を含む）
  @role_hierarchy %{
    owner: [:admin, :analyst, :viewer],
    admin: [:analyst, :viewer],
    analyst: [:viewer],
    viewer: []
  }
  
  # 各役割の権限定義
  @permissions %{
    owner: %{
      # 全権限
      "*" => [:create, :read, :update, :delete, :execute]
    },
    admin: %{
      # CRUD全許可
      projects: [:create, :read, :update, :delete],
      fundings: [:create, :read, :update, :delete],
      expenses: [:create, :read, :update, :delete],
      tools: [:create, :read, :update, :delete],
      analytics: [:read, :execute],
      simulations: [:create, :read, :execute],
      transactions: [:create, :read, :update, :delete],
      balances: [:read, :update]
    },
    analyst: %{
      # 読取 + 分析/シミュレーション実行、限定的作成
      projects: [:read, :create],
      fundings: [:read],
      expenses: [:read, :create],
      tools: [:read],
      analytics: [:read, :execute],
      simulations: [:create, :read, :execute],
      transactions: [:read],
      balances: [:read]
    },
    viewer: %{
      # 読取専用
      projects: [:read],
      fundings: [:read],
      expenses: [:read],
      tools: [:read],
      analytics: [:read],
      simulations: [:read],
      transactions: [:read],
      balances: [:read]
    }
  }
  
  @doc """
  アクターが特定のリソースに対してアクションを実行できるか判定。
  
  ## 例
  
      iex> Policy.can?(%{role: "admin"}, :update, :project)
      true
      
      iex> Policy.can?(%{role: "viewer"}, :create, :expense)
      false
  """
  @spec can?(actor(), action(), resource()) :: boolean()
  def can?(nil, _, _), do: false
  def can?(actor, action, resource) do
    role = extract_role(actor)
    action_atom = normalize_action(action)
    resource_atom = normalize_resource(resource)
    
    has_permission?(role, action_atom, resource_atom)
  end
  
  @doc """
  アクターが特定のリソースに対してアクションを実行できない場合にエラーを返す。
  
  ## 例
  
      iex> Policy.authorize!(%{role: "admin"}, :update, :project)
      :ok
      
      iex> Policy.authorize!(%{role: "viewer"}, :delete, :project)
      {:error, :forbidden}
  """
  @spec authorize!(actor(), action(), resource()) :: :ok | {:error, :forbidden}
  def authorize!(actor, action, resource) do
    if can?(actor, action, resource) do
      :ok
    else
      {:error, :forbidden}
    end
  end
  
  @doc """
  アクターの役割を取得。
  
  ## 例
  
      iex> Policy.get_role(%{role: "admin"})
      :admin
      
      iex> Policy.get_role(%{"role" => "viewer"})
      :viewer
  """
  @spec get_role(actor()) :: role() | nil
  def get_role(nil), do: nil
  def get_role(actor) when is_map(actor) do
    role = Map.get(actor, :role) || Map.get(actor, "role")
    normalize_role(role)
  end
  
  @doc """
  役割の権限一覧を取得。
  
  ## 例
  
      iex> Policy.get_permissions(:admin, :projects)
      [:create, :read, :update, :delete]
  """
  @spec get_permissions(role(), atom()) :: list(atom())
  def get_permissions(role, resource) do
    role
    |> get_role_permissions()
    |> Map.get(resource, [])
  end
  
  @doc """
  アクターが持つ全権限を取得。
  
  ## 例
  
      iex> Policy.get_all_permissions(%{role: "admin"})
      %{projects: [:create, :read, :update, :delete], ...}
  """
  @spec get_all_permissions(actor()) :: map()
  def get_all_permissions(actor) do
    role = get_role(actor)
    get_role_permissions(role)
  end
  
  @doc """
  特定のアクションが可能な役割リストを取得。
  
  ## 例
  
      iex> Policy.roles_with_permission(:delete, :project)
      [:owner, :admin]
  """
  @spec roles_with_permission(action(), resource()) :: list(role())
  def roles_with_permission(action, resource) do
    action_atom = normalize_action(action)
    resource_atom = normalize_resource(resource)
    
    [:owner, :admin, :analyst, :viewer]
    |> Enum.filter(fn role ->
      has_permission?(role, action_atom, resource_atom)
    end)
  end
  
  @doc """
  役割が上位役割かチェック。
  
  ## 例
  
      iex> Policy.is_superior_role?(:admin, :viewer)
      true
      
      iex> Policy.is_superior_role?(:viewer, :admin)
      false
  """
  @spec is_superior_role?(role(), role()) :: boolean()
  def is_superior_role?(role1, role2) do
    subordinates = Map.get(@role_hierarchy, role1, [])
    Enum.member?(subordinates, role2)
  end
  
  @doc """
  リソース所有者チェック。
  所有者は自身のリソースに対して追加権限を持つ。
  
  ## 例
  
      iex> Policy.is_owner?(%{id: 123}, %{user_id: 123})
      true
  """
  @spec is_owner?(actor(), resource()) :: boolean()
  def is_owner?(actor, resource) when is_map(actor) and is_map(resource) do
    actor_id = Map.get(actor, :id) || Map.get(actor, "id") || Map.get(actor, "sub")
    resource_owner_id = Map.get(resource, :user_id) || Map.get(resource, "user_id")
    
    actor_id != nil and actor_id == resource_owner_id
  end
  def is_owner?(_, _), do: false
  
  # プライベート関数
  
  defp extract_role(actor) when is_map(actor) do
    role = Map.get(actor, :role) || Map.get(actor, "role")
    normalize_role(role)
  end
  defp extract_role(_), do: nil
  
  defp normalize_role(role) when is_atom(role), do: role
  defp normalize_role(role) when is_binary(role) do
    case role do
      "owner" -> :owner
      "admin" -> :admin
      "analyst" -> :analyst
      "viewer" -> :viewer
      _ -> nil
    end
  end
  defp normalize_role(_), do: nil
  
  defp normalize_action(action) when is_atom(action), do: action
  defp normalize_action(action) when is_binary(action) do
    String.to_existing_atom(action)
  rescue
    ArgumentError -> String.to_atom(action)
  end
  
  defp normalize_resource(resource) when is_atom(resource), do: resource
  defp normalize_resource(resource) when is_binary(resource) do
    # 単数形を複数形に変換（簡易版）
    pluralized = 
      case resource do
        "project" -> "projects"
        "funding" -> "fundings"
        "expense" -> "expenses"
        "tool" -> "tools"
        "analytic" -> "analytics"
        "simulation" -> "simulations"
        "transaction" -> "transactions"
        "balance" -> "balances"
        r ->
          # ガード句内でString.ends_with?を使えないため、別途チェック
          if String.ends_with?(r, "s") do
            r
          else
            r <> "s"
          end
      end
    
    String.to_existing_atom(pluralized)
  rescue
    ArgumentError -> String.to_atom(resource)
  end
  defp normalize_resource(%{__struct__: module}), do: resource_from_module(module)
  defp normalize_resource(_), do: nil
  
  defp resource_from_module(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.to_atom()
    |> normalize_resource()
  end
  
  defp get_role_permissions(nil), do: %{}
  defp get_role_permissions(role) do
    Map.get(@permissions, role, %{})
  end
  
  defp has_permission?(nil, _, _), do: false
  defp has_permission?(role, action, resource) do
    permissions = get_role_permissions(role)
    
    # ワイルドカード権限チェック
    if Map.has_key?(permissions, "*") do
      Enum.member?(permissions["*"], action)
    else
      # 特定リソースの権限チェック
      resource_permissions = Map.get(permissions, resource, [])
      Enum.member?(resource_permissions, action)
    end
  end
  
  @doc """
  HTTPメソッドをアクションに変換。
  
  ## 例
  
      iex> Policy.action_from_method("GET")
      :read
      
      iex> Policy.action_from_method("POST")
      :create
  """
  @spec action_from_method(String.t()) :: atom()
  def action_from_method(method) when is_binary(method) do
    case String.upcase(method) do
      "GET" -> :read
      "POST" -> :create
      "PUT" -> :update
      "PATCH" -> :update
      "DELETE" -> :delete
      _ -> :unknown
    end
  end
  
  @doc """
  コントローラアクションをCRUDアクションに変換。
  
  ## 例
  
      iex> Policy.action_from_controller_action(:index)
      :read
      
      iex> Policy.action_from_controller_action(:create)
      :create
  """
  @spec action_from_controller_action(atom()) :: atom()
  def action_from_controller_action(action) when is_atom(action) do
    case action do
      :index -> :read
      :show -> :read
      :new -> :create
      :create -> :create
      :edit -> :update
      :update -> :update
      :delete -> :delete
      :destroy -> :delete
      # Analytics / Simulations
      :summary -> :read
      :kpis -> :read
      :roi -> :read
      :run -> :execute
      :simulate -> :execute
      _ -> action
    end
  end
  
  @doc """
  特定のスコープでのフィルタリング。
  ユーザーの役割に応じて見えるデータを制限。
  
  ## 例
  
      query |> Policy.scope(actor, :projects)
  """
  @spec scope(Ecto.Query.t(), actor(), resource()) :: Ecto.Query.t()
  def scope(query, actor, resource) do
    import Ecto.Query
    
    role = get_role(actor)
    actor_id = Map.get(actor, :id) || Map.get(actor, "id") || Map.get(actor, "sub")
    
    case {role, resource} do
      {:owner, _} ->
        # オーナーは全て見える
        query
        
      {:admin, _} ->
        # 管理者も全て見える
        query
        
      {:analyst, _} ->
        # アナリストは自分のものと公開されているもの
        from(q in query,
          where: q.user_id == ^actor_id or q.is_public == true or is_nil(q.user_id)
        )
        
      {:viewer, _} ->
        # 閲覧者は公開されているもののみ
        from(q in query,
          where: q.is_public == true
        )
        
      _ ->
        # 権限なしは何も見えない
        from(q in query, where: false)
    end
  rescue
    # スコープフィールドがない場合は元のクエリを返す
    _ -> query
  end
end
