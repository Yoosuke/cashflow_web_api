# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     CashFlowApi.Repo.insert!(%CashFlowApi.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias CashFlowApi.Projects.Project
alias CashFlowApi.Repo

IO.puts("🌱 Seeding database...")

# ================================
# Projects
# ================================
IO.puts("Creating projects...")

projects_data = [
  %{
    name: "ECサイトリニューアル",
    client: "株式会社ABC",
    status: :active,
    contract_type: :monthly,
    monthly_revenue: Decimal.new("1200000.00"),
    expected_duration: 6,
    start_date: ~D[2025-01-01],
    end_date: ~D[2025-06-30],
    description: "既存ECサイトのフルリニューアル。モバイル対応とパフォーマンス改善を含む。",
    risk_level: :medium,
    probability: 80
  },
  %{
    name: "在庫管理システム開発",
    client: "XYZ物流株式会社",
    status: :active,
    contract_type: :fixed,
    monthly_revenue: Decimal.new("800000.00"),
    expected_duration: 12,
    start_date: ~D[2024-10-01],
    end_date: ~D[2025-09-30],
    description: "クラウドベースの在庫管理システムの新規開発。リアルタイム在庫追跡機能を実装。",
    risk_level: :low,
    probability: 95
  },
  %{
    name: "AIチャットボット実装",
    client: "サポートテック社",
    status: :pending,
    contract_type: :monthly,
    monthly_revenue: Decimal.new("500000.00"),
    expected_duration: 3,
    start_date: ~D[2025-02-01],
    end_date: ~D[2025-04-30],
    description: "カスタマーサポート用AIチャットボットの開発と統合。",
    risk_level: :high,
    probability: 60
  },
  %{
    name: "モバイルアプリ開発",
    client: "フィットネスジャパン",
    status: :active,
    contract_type: :hourly,
    monthly_revenue: Decimal.new("1500000.00"),
    expected_duration: 9,
    start_date: ~D[2024-11-15],
    description: "iOS/Android対応のフィットネストラッキングアプリ開発。",
    risk_level: :medium,
    probability: 85
  },
  %{
    name: "データ分析基盤構築",
    client: "インサイト株式会社",
    status: :completed,
    contract_type: :fixed,
    monthly_revenue: Decimal.new("2000000.00"),
    expected_duration: 4,
    start_date: ~D[2024-06-01],
    end_date: ~D[2024-09-30],
    description: "BigQueryとTableauを使用したデータ分析基盤の構築。",
    risk_level: :low,
    probability: 100
  },
  %{
    name: "レガシーシステム移行",
    client: "伝統工業株式会社",
    status: :paused,
    contract_type: :monthly,
    monthly_revenue: Decimal.new("900000.00"),
    expected_duration: 18,
    start_date: ~D[2024-08-01],
    description: "オンプレミスからクラウドへの段階的移行プロジェクト。現在一時停止中。",
    risk_level: :high,
    probability: 70
  },
  %{
    name: "SaaS製品開発",
    client: "スタートアップX",
    status: :active,
    contract_type: :commission,
    monthly_revenue: Decimal.new("300000.00"),
    expected_duration: 24,
    start_date: ~D[2024-12-01],
    description: "B2B SaaS製品のMVP開発。売上の一部をコミッションとして受領。",
    risk_level: :high,
    probability: 50
  },
  %{
    name: "セキュリティ監査システム",
    client: "セキュアテック",
    status: :pending,
    contract_type: :fixed,
    monthly_revenue: Decimal.new("1100000.00"),
    expected_duration: 5,
    start_date: ~D[2025-03-01],
    end_date: ~D[2025-07-31],
    description: "自動化されたセキュリティ監査システムの開発。",
    risk_level: :medium,
    probability: 75
  }
]

Enum.each(projects_data, fn project_attrs ->
  %Project{}
  |> Project.changeset(project_attrs)
  |> Repo.insert!()
  |> tap(fn project ->
    IO.puts("  ✓ Created project: #{project.name}")
  end)
end)

IO.puts("\n✅ Seeding completed successfully!")
IO.puts("📊 Summary:")
IO.puts("  - #{length(projects_data)} projects created")
