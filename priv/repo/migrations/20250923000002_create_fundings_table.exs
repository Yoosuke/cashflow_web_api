defmodule CashFlowApi.Repo.Migrations.CreateFundingsTable do
  use Ecto.Migration

  def change do
    # 資金調達タイプのENUM型を作成
    execute(
      "CREATE TYPE funding_type AS ENUM ('investment', 'loan', 'grant', 'subsidy')",
      "DROP TYPE funding_type"
    )

    # 資金調達ステータスのENUM型を作成  
    execute(
      "CREATE TYPE funding_status AS ENUM ('received', 'pending', 'planned')",
      "DROP TYPE funding_status"
    )

    create table(:fundings, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      
      # 基本情報
      add :type, :funding_type, null: false
      add :source, :string, null: false
      add :amount, :decimal, precision: 18, scale: 4, null: false
      add :date, :date, null: false
      add :status, :funding_status, null: false
      
      # ローン関連（loan typeの場合に使用）
      add :interest_rate, :decimal, precision: 5, scale: 2  # 0-100% 
      add :repayment_period, :integer  # 返済期間（月数）
      add :monthly_payment, :decimal, precision: 18, scale: 4
      add :due_date, :date
      
      # その他情報
      add :conditions, :text
      add :notes, :text
      
      # 将来のプロジェクト紐付け用（nullable）
      add :project_id, references(:projects, type: :uuid, on_delete: :nilify_all)
      
      timestamps()
    end

    # インデックスの作成
    create index(:fundings, [:type])
    create index(:fundings, [:status])
    create index(:fundings, [:date])
    create index(:fundings, [:project_id])
    create index(:fundings, [:source])
  end
end
