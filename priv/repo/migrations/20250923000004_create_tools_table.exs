defmodule CashFlow.Repo.Migrations.CreateToolsTable do
  use Ecto.Migration

  def change do
    create table(:tools, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, null: false
      add :category, :string
      add :monthly_cost, :decimal, precision: 18, scale: 4, null: false, default: 0
      add :time_saved, :integer, default: 0  # hours per month
      add :revenue_contribution, :decimal, precision: 18, scale: 4, default: 0
      add :description, :text
      add :status, :string, null: false, default: "active"  # active, trial, cancelled
      add :vendor, :string
      add :contract_end_date, :date
      add :notes, :text
      
      timestamps()
    end

    # インデックス
    create index(:tools, [:status])
    create index(:tools, [:category])
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm", "DROP EXTENSION IF EXISTS pg_trgm"
    execute "CREATE INDEX tools_name_gin_idx ON tools USING gin (name gin_trgm_ops)", 
            "DROP INDEX IF EXISTS tools_name_gin_idx"
  end
end
