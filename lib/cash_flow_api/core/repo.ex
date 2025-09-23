defmodule CashFlowApi.Core.Repo do
  @moduledoc """
  データベースアクセスの共通基盤。
  
  共通クエリヘルパー、トランザクション管理、バッチ処理などの
  データベースアクセスに関する横断的機能を提供する。
  
  ## 使用例
  
      iex> query |> Core.Repo.paginate(page: 1, size: 20)
      {:ok, {[%Item{}, ...], %{total: 100, page: 1, size: 20}}}
      
      iex> Core.Repo.batch_insert_all(Item, items)
      {:ok, 1000}
  """
  
  alias CashFlowApi.Repo
  import Ecto.Query
  
  @type query :: Ecto.Query.t() | Ecto.Queryable.t()
  @type batch_result :: {:ok, non_neg_integer()} | {:error, term()}
  @type transaction_result :: {:ok, any()} | {:error, any()} | {:error, atom(), any(), map()}
  
  @doc """
  トランザクション内で複数の操作を実行する。
  
  ## 例
  
      Core.Repo.transaction_with(fn ->
        with {:ok, project} <- create_project(params),
             {:ok, _} <- create_initial_funding(project) do
          {:ok, project}
        end
      end)
  """
  @spec transaction_with((() -> any())) :: transaction_result()
  def transaction_with(fun) when is_function(fun, 0) do
    Repo.transaction(fn ->
      case fun.() do
        {:ok, result} -> result
        {:error, _} = error -> Repo.rollback(error)
        error -> Repo.rollback(error)
      end
    end)
    |> case do
      {:ok, result} -> {:ok, result}
      {:error, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end
  
  @doc """
  クエリの存在チェック。
  
  ## 例
  
      iex> from(p in Project, where: p.id == ^id) |> Core.Repo.exists?()
      true
  """
  @spec exists?(query()) :: boolean()
  def exists?(query) do
    query
    |> limit(1)
    |> select(true)
    |> Repo.one()
    |> case do
      nil -> false
      _ -> true
    end
  end
  
  @doc """
  バッチインサート（大量データの効率的な挿入）。
  
  ## 例
  
      Core.Repo.batch_insert_all(Expense, expense_maps, batch_size: 1000)
  """
  @spec batch_insert_all(atom(), list(map()), keyword()) :: batch_result()
  def batch_insert_all(schema, records, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 5000)
    timestamp = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    
    records_with_timestamps =
      records
      |> Enum.map(fn record ->
        record
        |> Map.put_new(:inserted_at, timestamp)
        |> Map.put_new(:updated_at, timestamp)
      end)
    
    try do
      count =
        records_with_timestamps
        |> Enum.chunk_every(batch_size)
        |> Enum.reduce(0, fn batch, acc ->
          {inserted, _} = Repo.insert_all(schema, batch, opts)
          acc + inserted
        end)
      
      {:ok, count}
    rescue
      e -> {:error, e}
    end
  end
  
  @doc """
  楽観ロック付き更新。
  
  ## 例
  
      Core.Repo.update_with_lock(project, changes, :lock_version)
  """
  @spec update_with_lock(Ecto.Schema.t(), map(), atom()) :: 
    {:ok, Ecto.Schema.t()} | {:error, :stale_entry | Ecto.Changeset.t()}
  def update_with_lock(record, changes, version_field \\ :lock_version) do
    current_version = Map.get(record, version_field) || 0
    
    changes_with_version = Map.put(changes, version_field, current_version + 1)
    
    case record.__struct__.changeset(record, changes_with_version) |> Repo.update() do
      {:ok, updated} -> 
        {:ok, updated}
      {:error, changeset} ->
        if Enum.any?(changeset.errors, fn {field, _} -> field == version_field end) do
          {:error, :stale_entry}
        else
          {:error, changeset}
        end
    end
  end
  
  @doc """
  リトライ付きトランザクション実行。
  デッドロック等の一時的エラーに対応。
  
  ## 例
  
      Core.Repo.retry_transaction(fn ->
        # 処理
      end, max_attempts: 3)
  """
  @spec retry_transaction(function(), keyword()) :: transaction_result()
  def retry_transaction(fun, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, 3)
    retry_delay = Keyword.get(opts, :retry_delay, 100)
    
    do_retry_transaction(fun, max_attempts, retry_delay, 1)
  end
  
  defp do_retry_transaction(_fun, max_attempts, _delay, attempt) when attempt > max_attempts do
    {:error, :max_attempts_exceeded}
  end
  
  defp do_retry_transaction(fun, max_attempts, delay, attempt) do
    case transaction_with(fun) do
      {:ok, result} -> 
        {:ok, result}
      
      {:error, %{postgres: %{code: :serialization_failure}}} ->
        Process.sleep(delay * attempt)
        do_retry_transaction(fun, max_attempts, delay, attempt + 1)
      
      {:error, %{postgres: %{code: :deadlock_detected}}} ->
        Process.sleep(delay * attempt)
        do_retry_transaction(fun, max_attempts, delay, attempt + 1)
      
      error -> 
        error
    end
  end
  
  @doc """
  プリロード最適化。N+1クエリを防ぐ。
  
  ## 例
  
      projects
      |> Core.Repo.preload_assoc([:fundings, :expenses])
  """
  @spec preload_assoc(list() | struct(), list(atom() | keyword())) :: list() | struct()
  def preload_assoc(data, associations) do
    Repo.preload(data, associations)
  end
  
  @doc """
  総件数付きのページネーション。
  （Paginationモジュールと連携用の基礎実装）
  
  ## 例
  
      from(p in Project)
      |> Core.Repo.paginate_with_count(page: 2, size: 20)
  """
  @spec paginate_with_count(query(), keyword()) :: 
    {:ok, {list(), map()}} | {:error, term()}
  def paginate_with_count(query, opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    size = Keyword.get(opts, :size, 20)
    
    offset = (page - 1) * size
    
    try do
      total = Repo.aggregate(query, :count, :id)
      
      results =
        query
        |> limit(^size)
        |> offset(^offset)
        |> Repo.all()
      
      meta = %{
        page: page,
        size: size,
        total: total,
        total_pages: div(total + size - 1, size)
      }
      
      {:ok, {results, meta}}
    rescue
      e -> {:error, e}
    end
  end
  
  @doc """
  バルクアップデート。
  
  ## 例
  
      Core.Repo.bulk_update(Project, 
        [%{id: id1, status: "completed"}, %{id: id2, status: "paused"}],
        [:status])
  """
  @spec bulk_update(atom(), list(map()), list(atom())) :: batch_result()
  def bulk_update(schema, records, fields) do
    timestamp = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    
    records_with_timestamps =
      records
      |> Enum.map(fn record ->
        Map.put(record, :updated_at, timestamp)
      end)
    
    try do
      {count, _} = Repo.insert_all(
        schema,
        records_with_timestamps,
        on_conflict: {:replace, [:updated_at | fields]},
        conflict_target: :id
      )
      
      {:ok, count}
    rescue
      e -> {:error, e}
    end
  end
  
  @doc """
  ソフトデリート。論理削除を実行。
  
  ## 例
  
      Core.Repo.soft_delete(project)
  """
  @spec soft_delete(Ecto.Schema.t()) :: {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def soft_delete(record) do
    timestamp = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    
    record
    |> Ecto.Changeset.change(deleted_at: timestamp)
    |> Repo.update()
  end
  
  @doc """
  アクティブなレコードのみを取得するスコープ。
  
  ## 例
  
      from(p in Project)
      |> Core.Repo.active()
      |> Repo.all()
  """
  @spec active(query()) :: query()
  def active(query) do
    from(q in query, where: is_nil(q.deleted_at))
  end
end
