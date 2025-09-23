defmodule CashFlowApi.Repo.Migrations.CreateProjectsTable do
  use Ecto.Migration

  def change do
    # Create ENUM types for PostgreSQL
    execute """
    CREATE TYPE project_status AS ENUM ('active', 'pending', 'completed', 'paused')
    """, "DROP TYPE project_status"
    
    execute """
    CREATE TYPE contract_type AS ENUM ('fixed', 'monthly', 'hourly', 'commission')
    """, "DROP TYPE contract_type"
    
    execute """
    CREATE TYPE risk_level AS ENUM ('low', 'medium', 'high')
    """, "DROP TYPE risk_level"

    # Enable pg_trgm extension for trigram search
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm", "DROP EXTENSION IF EXISTS pg_trgm"
    
    create table(:projects, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, null: false
      add :client, :string
      add :status, :string, null: false, default: "pending"
      add :contract_type, :string
      add :monthly_revenue, :decimal, precision: 18, scale: 4, null: false, default: 0
      add :expected_duration, :integer
      add :start_date, :date, null: false
      add :end_date, :date
      add :description, :text
      add :risk_level, :string, default: "medium"
      add :probability, :integer, default: 100
      
      timestamps()
    end
    
    # Create indexes for performance optimization
    create index(:projects, [:status])
    create index(:projects, [:contract_type])
    create index(:projects, [:start_date])
    
    # Create GIN index for trigram search on name
    execute """
    CREATE INDEX projects_name_trgm_idx ON projects USING gin (name gin_trgm_ops)
    """, "DROP INDEX projects_name_trgm_idx"
    
    # Add constraints
    create constraint(:projects, :probability_range, 
      check: "probability >= 0 AND probability <= 100")
    
    create constraint(:projects, :monthly_revenue_positive, 
      check: "monthly_revenue >= 0")
    
    create constraint(:projects, :expected_duration_positive, 
      check: "expected_duration IS NULL OR expected_duration >= 0")
    
    create constraint(:projects, :valid_date_range,
      check: "end_date IS NULL OR end_date >= start_date")
  end
  
  def down do
    drop table(:projects)
    
    execute "DROP TYPE IF EXISTS project_status CASCADE"
    execute "DROP TYPE IF EXISTS contract_type CASCADE"
    execute "DROP TYPE IF EXISTS risk_level CASCADE"
  end
end
