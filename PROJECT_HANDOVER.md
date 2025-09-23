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
| #6 | Projects Context | 🔜 次 | 3h |
| #7 | Projects API | 未着手 | 3h |
| #8 | Fundings 完全実装 | 未着手 | 4h |
| #9 | Expenses 完全実装 | 未着手 | 4h |
| #10 | Tools 完全実装 | 未着手 | 3h |

### Phase 2-4: 未着手
- Phase 2: 会計基盤 & 集計機能（14h）
- Phase 3: シミュレーション機能（8h）
- Phase 4: 品質向上 & 最適化（12h）

**総進捗**: 14h / 65h 完了（約22%）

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

### 3. 開発ツール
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
- `/ISSUE_5_COMPLETION_REPORT.md` - Projectsスキーマ実装詳細 ✅ NEW
- `/ISSUE_6_HANDOVER.md` - Projects Context引き継ぎ ✅ NEW
- `/ISSUE_6_IMPLEMENTATION_GUIDE.md` - 実装ガイド ✅ NEW
- `コーディングルール` - 開発規約

### 実装済みコード
```
lib/
├── cash_flow_api/
│   ├── core/          # 共通基盤
│   │   ├── repo.ex
│   │   ├── filtering.ex
│   │   ├── sort.ex
│   │   ├── pagination.ex
│   │   └── money.ex
│   ├── auth/          # 認証
│   │   ├── policy.ex
│   │   └── token.ex
│   └── projects/      # Projectsドメイン ✅ NEW
│       └── project.ex # スキーマ定義
└── cash_flow_api_web/
    └── plugs/         # ミドルウェア
        ├── auth.ex
        └── require_role.ex
```

---

## 🎯 次のアクション（Issue #6）

### 実装内容
1. Projects Context（公開API）実装
2. list_projects/1（フィルタ、ソート、ページング）
3. CRUD操作（get, create, update, delete）
4. ProjectQueryモジュール（読取最適化）
5. ユニットテスト作成

### コマンド
```bash
cd /Users/dev/Desktop/cash_flow_api
git checkout -b feature/issue6-projects-context
touch lib/cash_flow_api/projects/projects.ex
touch lib/cash_flow_api/projects/project_query.ex
```

### 詳細
→ `/ISSUE_6_HANDOVER.md` - 引き継ぎ情報
→ `/ISSUE_6_IMPLEMENTATION_GUIDE.md` - 実装ガイド

---

## 💡 開発のコツ

### パイプ演算子の活用
```elixir
# Coreモジュールは連結可能
Project
|> Core.Filtering.apply(filters, allowed: [:status, :client])
|> Core.Sort.apply(sort_fields)
|> Core.Pagination.paginate(params)
```

### エラーハンドリング統一
```elixir
# 常にタプルで返す
{:ok, result} | {:error, reason}

# withで連鎖
with {:ok, project} <- create_project(attrs),
     {:ok, _} <- notify_creation(project) do
  {:ok, project}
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
if Auth.can?(conn, :update, project) do
  # 更新処理
end
```

---

## ⚠️ 注意事項

1. **Decimal精度**: 金額は必ずDecimal型、文字列で返却
2. **タイムゾーン**: UTC保存、Asia/Tokyo表示
3. **UUID v7**: 主キーは全てUUID
4. **純粋関数**: 副作用は境界層に隔離
5. **テスト**: 新規コードには必ずテスト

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
最終完了: Issue #5 - Projects ドメイン スキーマ & Migration ✅
次の実装: Issue #6 - Projects Context（公開API）
