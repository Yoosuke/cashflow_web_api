defmodule CashFlowApi.Repo.Migrations.CreateExpensesTable do
  use Ecto.Migration

  def change do
    # 経費カテゴリのENUM型を作成
    execute(
      "CREATE TYPE expense_category AS ENUM ('fixed', 'variable', 'project_specific')",
      "DROP TYPE expense_category"
    )

    # 頻度のENUM型を作成  
    execute(
      "CREATE TYPE expense_frequency AS ENUM ('monthly', 'quarterly', 'yearly', 'one_time')",
      "DROP TYPE expense_frequency"
    )
    
    # 優先度のENUM型を作成
    execute(
      "CREATE TYPE expense_priority AS ENUM ('high', 'medium', 'low')",
      "DROP TYPE expense_priority"
    )

    create table(:expenses, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      
      # 基本情報
      add :name, :string, null: false
      add :category, :expense_category, null: false
      add :amount, :decimal, precision: 18, scale: 4, null: false
      add :description, :text
      
      # 削減可能性
      add :is_reducible, :boolean, default: false, null: false
      add :reduction_potential, :integer, default: 0  # 0-100%
      
      # 優先度と頻度
      add :priority, :expense_priority, default: "medium"
      add :frequency, :expense_frequency, default: "monthly", null: false
      
      # ベンダー情報
      add :vendor, :string
      add :contract_end_date, :date
      
      # その他
      add :notes, :text
      add :is_essential, :boolean, default: true, null: false
      
      # 開始日・終了日（定期的な経費の場合）
      add :start_date, :date
      add :end_date, :date
      
      timestamps()
    end

    # インデックスの作成
    create index(:expenses, [:category])
    create index(:expenses, [:frequency])
    create index(:expenses, [:vendor])
    create index(:expenses, [:priority])
    create index(:expenses, [:is_essential])
    create index(:expenses, [:start_date])
    create index(:expenses, [:end_date])
    
    # gin_trgmインデックス（部分一致検索用）
    execute(
      "CREATE EXTENSION IF NOT EXISTS pg_trgm",
      "-- No rollback for extension"
    )
    execute(
      "CREATE INDEX expenses_name_gin_trgm_idx ON expenses USING gin (name gin_trgm_ops)",
      "DROP INDEX expenses_name_gin_trgm_idx"
    )
    execute(
      "CREATE INDEX expenses_vendor_gin_trgm_idx ON expenses USING gin (vendor gin_trgm_ops)",
      "DROP INDEX expenses_vendor_gin_trgm_idx"
    )
    
    # 配賦テーブル（経費を複数プロジェクトに配分）
    create table(:expense_allocations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :expense_id, references(:expenses, type: :uuid, on_delete: :delete_all), null: false
      add :project_id, references(:projects, type: :uuid, on_delete: :delete_all), null: false
      add :ratio, :decimal, precision: 5, scale: 2, null: false  # 0-100%
      add :notes, :text
      
      timestamps()
    end
    
    create unique_index(:expense_allocations, [:expense_id, :project_id])
    create index(:expense_allocations, [:expense_id])
    create index(:expense_allocations, [:project_id])
    
    # 配賦比率の合計が100%を超えないようにする制約
    execute(
      """
      CREATE OR REPLACE FUNCTION check_allocation_ratio_sum()
      RETURNS TRIGGER AS $$
      DECLARE
        total_ratio DECIMAL;
      BEGIN
        SELECT SUM(ratio) INTO total_ratio
        FROM expense_allocations
        WHERE expense_id = NEW.expense_id
        AND id != COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid);
        
        IF (COALESCE(total_ratio, 0) + NEW.ratio) > 100 THEN
          RAISE EXCEPTION 'Total allocation ratio cannot exceed 100%%';
        END IF;
        
        RETURN NEW;
      END;
      $$ LANGUAGE plpgsql;
      """,
      "DROP FUNCTION IF EXISTS check_allocation_ratio_sum()"
    )
    
    execute(
      """
      CREATE TRIGGER check_allocation_ratio_trigger
      BEFORE INSERT OR UPDATE ON expense_allocations
      FOR EACH ROW EXECUTE FUNCTION check_allocation_ratio_sum();
      """,
      "DROP TRIGGER IF EXISTS check_allocation_ratio_trigger ON expense_allocations"
    )
  end
end
