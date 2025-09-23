defmodule CashFlowApi.Auth.PolicyTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Auth.Policy
  
  describe "can?/3" do
    test "owner can do everything" do
      actor = %{role: "owner"}
      
      assert Policy.can?(actor, :create, :projects)
      assert Policy.can?(actor, :read, :projects)
      assert Policy.can?(actor, :update, :projects)
      assert Policy.can?(actor, :delete, :projects)
      assert Policy.can?(actor, :execute, :simulations)
    end
    
    test "admin has full CRUD permissions" do
      actor = %{role: "admin"}
      
      assert Policy.can?(actor, :create, :projects)
      assert Policy.can?(actor, :read, :projects)
      assert Policy.can?(actor, :update, :projects)
      assert Policy.can?(actor, :delete, :projects)
      assert Policy.can?(actor, :execute, :simulations)
    end
    
    test "analyst has read and limited create permissions" do
      actor = %{role: "analyst"}
      
      assert Policy.can?(actor, :create, :projects)
      assert Policy.can?(actor, :read, :projects)
      refute Policy.can?(actor, :update, :projects)
      refute Policy.can?(actor, :delete, :projects)
      assert Policy.can?(actor, :execute, :simulations)
    end
    
    test "viewer has read-only permissions" do
      actor = %{role: "viewer"}
      
      refute Policy.can?(actor, :create, :projects)
      assert Policy.can?(actor, :read, :projects)
      refute Policy.can?(actor, :update, :projects)
      refute Policy.can?(actor, :delete, :projects)
      refute Policy.can?(actor, :execute, :simulations)
    end
    
    test "nil actor has no permissions" do
      refute Policy.can?(nil, :read, :projects)
    end
    
    test "handles string actions and resources" do
      actor = %{role: "admin"}
      
      assert Policy.can?(actor, "create", "project")
      assert Policy.can?(actor, "read", "projects")
    end
  end
  
  describe "authorize!/3" do
    test "returns :ok when authorized" do
      actor = %{role: "admin"}
      assert :ok == Policy.authorize!(actor, :update, :projects)
    end
    
    test "returns error when not authorized" do
      actor = %{role: "viewer"}
      assert {:error, :forbidden} == Policy.authorize!(actor, :delete, :projects)
    end
  end
  
  describe "get_role/1" do
    test "extracts role from atom key" do
      assert :admin == Policy.get_role(%{role: "admin"})
    end
    
    test "extracts role from string key" do
      assert :viewer == Policy.get_role(%{"role" => "viewer"})
    end
    
    test "returns nil for invalid role" do
      assert nil == Policy.get_role(%{role: "invalid"})
      assert nil == Policy.get_role(%{})
      assert nil == Policy.get_role(nil)
    end
  end
  
  describe "get_permissions/2" do
    test "returns permissions for role and resource" do
      permissions = Policy.get_permissions(:admin, :projects)
      
      assert Enum.member?(permissions, :create)
      assert Enum.member?(permissions, :read)
      assert Enum.member?(permissions, :update)
      assert Enum.member?(permissions, :delete)
    end
    
    test "returns empty list for invalid combinations" do
      assert [] == Policy.get_permissions(:invalid_role, :projects)
      assert [] == Policy.get_permissions(:viewer, :invalid_resource)
    end
  end
  
  describe "get_all_permissions/1" do
    test "returns all permissions for actor" do
      actor = %{role: "analyst"}
      permissions = Policy.get_all_permissions(actor)
      
      assert Map.has_key?(permissions, :projects)
      assert Map.has_key?(permissions, :simulations)
      assert Enum.member?(permissions[:projects], :read)
      assert Enum.member?(permissions[:simulations], :execute)
    end
  end
  
  describe "roles_with_permission/2" do
    test "returns roles that have specific permission" do
      roles = Policy.roles_with_permission(:delete, :projects)
      
      assert Enum.member?(roles, :owner)
      assert Enum.member?(roles, :admin)
      refute Enum.member?(roles, :analyst)
      refute Enum.member?(roles, :viewer)
    end
    
    test "returns roles that can execute simulations" do
      roles = Policy.roles_with_permission(:execute, :simulations)
      
      assert Enum.member?(roles, :owner)
      assert Enum.member?(roles, :admin)
      assert Enum.member?(roles, :analyst)
      refute Enum.member?(roles, :viewer)
    end
  end
  
  describe "is_superior_role?/2" do
    test "owner is superior to all" do
      assert Policy.is_superior_role?(:owner, :admin)
      assert Policy.is_superior_role?(:owner, :analyst)
      assert Policy.is_superior_role?(:owner, :viewer)
    end
    
    test "admin is superior to analyst and viewer" do
      refute Policy.is_superior_role?(:admin, :owner)
      assert Policy.is_superior_role?(:admin, :analyst)
      assert Policy.is_superior_role?(:admin, :viewer)
    end
    
    test "analyst is superior to viewer only" do
      refute Policy.is_superior_role?(:analyst, :owner)
      refute Policy.is_superior_role?(:analyst, :admin)
      assert Policy.is_superior_role?(:analyst, :viewer)
    end
    
    test "viewer is not superior to anyone" do
      refute Policy.is_superior_role?(:viewer, :owner)
      refute Policy.is_superior_role?(:viewer, :admin)
      refute Policy.is_superior_role?(:viewer, :analyst)
    end
    
    test "role is not superior to itself" do
      refute Policy.is_superior_role?(:admin, :admin)
      refute Policy.is_superior_role?(:viewer, :viewer)
    end
  end
  
  describe "is_owner?/2" do
    test "returns true when actor owns resource" do
      actor = %{id: 123}
      resource = %{user_id: 123}
      
      assert Policy.is_owner?(actor, resource)
    end
    
    test "returns false when actor doesn't own resource" do
      actor = %{id: 123}
      resource = %{user_id: 456}
      
      refute Policy.is_owner?(actor, resource)
    end
    
    test "handles string keys" do
      actor = %{"id" => 123}
      resource = %{"user_id" => 123}
      
      assert Policy.is_owner?(actor, resource)
    end
    
    test "uses sub field for JWT claims" do
      actor = %{"sub" => "123"}
      resource = %{user_id: "123"}
      
      assert Policy.is_owner?(actor, resource)
    end
    
    test "returns false for nil or missing fields" do
      refute Policy.is_owner?(%{}, %{user_id: 123})
      refute Policy.is_owner?(%{id: 123}, %{})
      refute Policy.is_owner?(nil, %{user_id: 123})
      refute Policy.is_owner?(%{id: 123}, nil)
    end
  end
  
  describe "action_from_method/1" do
    test "maps HTTP methods to actions" do
      assert :read == Policy.action_from_method("GET")
      assert :create == Policy.action_from_method("POST")
      assert :update == Policy.action_from_method("PUT")
      assert :update == Policy.action_from_method("PATCH")
      assert :delete == Policy.action_from_method("DELETE")
      assert :unknown == Policy.action_from_method("OPTIONS")
    end
    
    test "handles case insensitive methods" do
      assert :read == Policy.action_from_method("get")
      assert :create == Policy.action_from_method("Post")
    end
  end
  
  describe "action_from_controller_action/1" do
    test "maps controller actions to CRUD actions" do
      assert :read == Policy.action_from_controller_action(:index)
      assert :read == Policy.action_from_controller_action(:show)
      assert :create == Policy.action_from_controller_action(:new)
      assert :create == Policy.action_from_controller_action(:create)
      assert :update == Policy.action_from_controller_action(:edit)
      assert :update == Policy.action_from_controller_action(:update)
      assert :delete == Policy.action_from_controller_action(:delete)
      assert :delete == Policy.action_from_controller_action(:destroy)
    end
    
    test "maps analytics actions" do
      assert :read == Policy.action_from_controller_action(:summary)
      assert :read == Policy.action_from_controller_action(:kpis)
      assert :read == Policy.action_from_controller_action(:roi)
      assert :execute == Policy.action_from_controller_action(:run)
      assert :execute == Policy.action_from_controller_action(:simulate)
    end
    
    test "returns action as-is for unknown actions" do
      assert :custom == Policy.action_from_controller_action(:custom)
    end
  end
end
