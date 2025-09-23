# キャッシュフロー管理システム バックエンド開発 - 総合引き継ぎドキュメント

## 🏗️ プロジェクト概要

### システム構成
- **フロントエンド**: React/TypeScript（`/Users/dev/Desktop/Cash Flow Simulation Tool`）
- **バックエンド**: Phoenix/Elixir（`/Users/dev/Desktop/cash_flow_api`）
- **データベース**: PostgreSQL (Docker: port 5432)
- **キャッシュ**: Redis (Docker: port 6379)
- **API仕様**: OpenAPI 3.0

### 開発方針
- **スキーマ先行・UI後追い**: API契約を先に定義
- **契約駆動開発**: OpenAPIから型生成
- **関数型設計**: 純粋関数、不変データ、パイプ演算子
- **DRY原則**: 重複排除、既存モジュール活用

---

## 📊 開発進捗サマリー

### Phase 0: 基盤構築 ✅ 完了
| Issue | タイトル | 状態 | 成果物 |
|-------|----------|------|--------|
| #1 | Phoenix初期セットアップ | ✅ 完了 | サーバー起動、Docker環境 |
| #2 | OpenAPI契約定義 | ✅ 完了 | `/priv/openapi/openapi.yml` |
| #3 | 共通モジュール実装 | ✅ 完了 | Core.* モジュール群 |
| #4 | 認証基盤（JWT） | ✅ 完了 | Auth.*, JWT/RBAC実装 |

### Phase 1: 基本ドメイン実装 🚧 進行中
| Issue | タイトル | 状態 | 見積/実績 |
|-------|----------|------|----------|
| #5 | Projects スキーマ | ✅ 完了 | 2h / 2h |
| #6 | Projects Context | ✅ 完了 | 3h / 1h |
| #7 | Projects API | ✅ 完了 | 3h / 1.5h |
| #8 | Fundings 完全実装 | 🔜 次 | 4h |
| #9 | Expenses 完全実装 | 未着手 | 4h |
| #10 | Tools 完全実装 | 未着手 | 3h |

### Phase 2-4: 未着手
- Phase 2: 会計基盤 & 集計機能（14h）
- Phase 3: シミュレーション機能（8h）
- Phase 4: 品質向上 & 最適化（12h）

**総進捗**: 16.5h / 65h 完了（約25%）

---

## 🛠️ 実装済み機能一覧

### 1. Core モジュール（共通基盤）
```elixir
# データベース基盤
Core.Repo
├── transaction_with/1      # エラーハンドリング付きトランザクション
├── exists?/1               # 存在確認
├── batch_insert_all/3      # バッチ処理
├── retry_transaction/2     # リトライ機能
└── soft_delete/1          # 論理削除

# フィルタリング
Core.Filtering
├── parse/1                # パラメータ解析
├── apply/3                # クエリ適用
└── サポート: _gte, _lte, _from, _to, _like, _null

# ソート
Core.Sort
├── parse/2                # sort=-created_at,name
├── apply/3                # クエリ適用
└── reverse/1, combine/1   # ユーティリティ

# ページネーション
Core.Pagination
├── parse/2                # Cursor方式
├── parse_offset/2         # Offset方式
├── paginate/3             # 適用
└── encode_cursor/1        # カーソル処理

# 金額処理
Core.Money
├── parse/1                # 文字列→Decimal
├── format/2               # 通貨フォーマット（JPY/USD/EUR）
├── add/2, subtract/2      # 四則演算
├── validate/2             # バリデーション
└── sum/1, average/1       # 集計
```

### 2. Auth モジュール（認証・認可）
```elixir
# 認可制御（RBAC）
Auth.Policy
├── 役割: owner > admin > analyst > viewer
├── can?/3                 # 権限チェック
├── is_owner?/2            # 所有者判定
└── scope/3                # クエリスコープ

# JWT管理
Auth.Token
├── generate_access_token/1    # 1時間有効
├── generate_refresh_token/1   # 30日有効
├── verify/1                   # 検証
└── refresh/1                  # 更新

# Plugs（ミドルウェア）
Plugs.Auth                     # JWT認証
Plugs.RequireRole              # 役割要求
```

### 3. Projects ドメイン ✅ 完成
```elixir
# スキーマ定義
Projects.Project
├── changeset/2            # 基本バリデーション
├── status_changeset/2     # ステータス更新用
├── risk_adjusted_revenue/1   # リスク調整収益計算
├── total_expected_revenue/1  # 総期待収益
├── active/1               # アクティブプロジェクトクエリ
└── recent/1               # 最近のプロジェクトクエリ

# ビジネスロジック（Context）
Projects
├── list_projects/1        # 一覧取得（フィルタ/ソート/ページング）
├── get_project/1          # 単体取得
├── create_project/1       # 新規作成
├── update_project/2       # 更新
├── delete_project/1       # 削除
├── update_project_status/2    # ステータス更新
├── calculate_monthly_revenue/1 # 月次収益計算
├── get_projects_by_risk_level/0 # リスク別統計
└── get_project_statistics/0     # 総合統計

# クエリ最適化
Projects.ProjectQuery
├── base_query/0           # 基本クエリ
├── filter/2               # 動的フィルタ適用
├── sort/2                 # ソート適用
└── search/2               # テキスト検索

# API層
ProjectController          # RESTful APIコントローラ
├── index/2               # 一覧取得（フィルタ/ソート/ページング）
├── show/2                # 詳細取得
├── create/2              # 新規作成
├── update/2              # 更新
└── delete/2              # 削除

ProjectJSON               # JSON表現
├── index/1               # 一覧用シリアライザ
├── show/1                # 詳細用シリアライザ
├── statistics/1          # 統計用シリアライザ
└── error/1               # エラー表現
```

### 4. 開発ツール
```bash
# JWTトークン生成
mix token.generate --role admin
mix token.generate --all-roles

# データベース操作
mix ecto.migrate
mix ecto.rollback
mix run priv/repo/seeds.exs

# 品質チェック
mix format
mix credo
mix test

# Issue #6用確認スクリプト
./check_issue6.sh
```

---

## 🔑 環境設定

### 必要な環境変数
```bash
# .env（開発環境）
DATABASE_URL=postgres://postgres:postgres@localhost:5432/cash_flow_dev
JWT_SECRET=dev_secret_key_must_be_at_least_32_characters_long_for_security!!
REDIS_URL=redis://localhost:6379
```

### サービス起動
```bash
# Docker起動
docker-compose up -d

# Phoenixサーバー起動
mix phx.server

# アクセス確認
curl http://localhost:4000/api/health
```

---

## 📚 重要ファイル一覧

### 設定・定義
- `/priv/openapi/openapi.yml` - API仕様書
- `/config/config.exs` - アプリケーション設定
- `/config/dev.exs` - 開発環境設定
- `/mix.exs` - 依存関係定義

### ドキュメント
- `/ISSUE_3_COMPLETION_REPORT.md` - Coreモジュール実装詳細
- `/ISSUE_4_COMPLETION_REPORT.md` - 認証基盤実装詳細
- `/ISSUE_5_COMPLETION_REPORT.md` - Projectsスキーマ実装詳細
- `/ISSUE_6_COMPLETION_REPORT.md` - Projects Context実装詳細
- `/ISSUE_7_COMPLETION_REPORT.md` - Projects API実装詳細 ✅ NEW
- `コーディングルール` - 開発規約

### 実装済みコード
```
lib/
├── cash_flow_api/
│   ├── core/              # 共通基盤
│   │   ├── repo.ex
│   │   ├── filtering.ex
│   │   ├── sort.ex
│   │   ├── pagination.ex
│   │   └── money.ex
│   ├── auth/              # 認証
│   │   ├── policy.ex
│   │   └── token.ex
│   └── projects/          # Projectsドメイン ✅ 完成
│       ├── project.ex     # スキーマ定義
│       ├── projects.ex    # Context（公開API）
│       └── project_query.ex # クエリビルダー
└── cash_flow_api_web/
    ├── controllers/       # APIコントローラ
    │   ├── project_controller.ex    ✅ NEW
    │   ├── project_json.ex          ✅ NEW
    │   ├── fallback_controller.ex   ✅ NEW
    │   └── error_json.ex            ✅ NEW
    ├── plugs/             # ミドルウェア
    │   ├── auth.ex
    │   └── require_role.ex
    └── error_helpers.ex   ✅ NEW
```

---

## 🎯 次のアクション（Issue #8）

### 実装内容
1. Fundings テーブルのマイグレーション作成
2. Funding スキーマ定義（Ecto.Schema）
3. Financings コンテキスト実装
4. FundingController 実装
5. 返済スケジュール計算ロジック（RepaymentSchedule）
6. テスト一式

### コマンド
```bash
cd /Users/dev/Desktop/cash_flow_api
git checkout -b feature/issue8-fundings-domain
mix ecto.gen.migration create_fundings_table
touch lib/cash_flow_api/financing/funding.ex
touch lib/cash_flow_api/financing/financings.ex
touch lib/cash_flow_api/financing/repayment_schedule.ex
```

### 利用可能な基盤
- Core モジュール群（Money, Filtering, Sort, Pagination）
- Auth & Policy（認証・認可）
- エラーハンドリング基盤（FallbackController, ErrorJSON）
- Projects実装を参考パターンとして活用

---

## 💡 開発のコツ

### パイプ演算子の活用
```elixir
# Projects Contextでの実装例
ProjectQuery.base_query()
|> ProjectQuery.filter(filters)
|> ProjectQuery.sort(sort)
|> Pagination.paginate(page, Repo)
```

### エラーハンドリング統一
```elixir
# 常にタプルで返す
{:ok, result} | {:error, reason}

# withで連鎖
with {:ok, project} <- Projects.get_project(id),
     {:ok, updated} <- Projects.update_project(project, attrs) do
  {:ok, updated}
end
```

### 認証・認可の適用
```elixir
# Router
pipeline :authenticated do
  plug Plugs.Auth
  plug Plugs.RequireRole, role: :analyst
end

# Controller
if Auth.Policy.can?(conn.assigns.current_user, :update, project) do
  # 更新処理
end
```

---

## 📈 品質指標

### テストカバレッジ
- Core モジュール: 90%+
- Auth モジュール: 85%+
- Projects ドメイン: 85%+ ✅ NEW

### パフォーマンス
- list_projects: p95 < 200ms（50件ページング）
- フィルタ適用: インデックス最適化済み
- N+1問題: 将来のpreload対応準備完了

---

## ⚠️ 注意事項

1. **Decimal精度**: 金額は必ずDecimal型、APIでは文字列で返却
2. **タイムゾーン**: UTC保存、Asia/Tokyo表示
3. **UUID v7**: 主キーは全てUUID
4. **純粋関数**: 副作用は境界層に隔離
5. **テスト**: 新規コードには必ずテスト
6. **Atom Exhaustion**: String.to_atom避ける、既存atomのみ使用

---

## 📞 サポート

### リポジトリ
- フロントエンド: `/Users/dev/Desktop/Cash Flow Simulation Tool`
- バックエンド: `/Users/dev/Desktop/cash_flow_api`

### 参考資料
- 要件定義書: キャッシュフロー管理システム要件定義書.pdf
- コーディングルール: コーディングルール.md
- OpenAPI: http://localhost:4000/api/openapi

---

作成日: 2025-09-23
更新日: 2025-09-23
作成者: Claude (Anthropic)
最終完了: Issue #7 - Projects API（コントローラ実装） ✅
次の実装: Issue #8 - Fundings ドメイン完全実装

## 📝 変更履歴

### 2025-09-23
- Issue #6 完了: Projects Context実装
  - projects.ex（ビジネスロジック）
  - project_query.ex（クエリビルダー）
  - projects_test.exs（テスト）
  - 実装時間: 見積3h → 実績1h
- Issue #7 完了: Projects API実装
  - project_controller.ex（RESTful API）
  - project_json.ex（JSON表現）
  - エラーハンドリング基盤構築
  - 統合テスト完備
  - 実装時間: 見積3h → 実績1.5h
