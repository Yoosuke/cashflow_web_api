defmodule CashFlowApi.Financing.Financings do
  @moduledoc """
  資金調達管理のためのコンテキストモジュール。
  
  資金調達（Funding）に関するビジネスロジックと
  データアクセスを提供します。
  """

  import Ecto.Query, warn: false
  
  alias CashFlowApi.Core.Repo
  alias CashFlowApi.Core.Pagination
  alias CashFlowApi.Financing.{Funding, FundingQuery}
  alias Decimal

  @type funding_attrs :: %{
          optional(:type) => atom() | String.t(),
          optional(:source) => String.t(),
          optional(:amount) => Decimal.t() | String.t() | number(),
          optional(:date) => Date.t() | String.t(),
          optional(:status) => atom() | String.t(),
          optional(:interest_rate) => Decimal.t() | String.t() | number(),
          optional(:repayment_period) => integer(),
          optional(:monthly_payment) => Decimal.t() | String.t() | number(),
          optional(:due_date) => Date.t() | String.t(),
          optional(:conditions) => String.t(),
          optional(:notes) => String.t(),
          optional(:project_id) => String.t()
        }

  @doc """
  資金調達の一覧を取得する。

  ## オプション
  - `:filters` - フィルタ条件
  - `:sort` - ソート条件
  - `:page` - ページネーション設定
  - `:preload` - プリロードする関連

  ## Examples

      iex> list_fundings(filters: %{status: "received"}, sort: "-date")
      {:ok, %{data: [%Funding{}, ...], meta: %{...}}}

  """
  @spec list_fundings(keyword()) :: {:ok, map()} | {:error, term()}
  def list_fundings(opts \\ []) do
    filters = Keyword.get(opts, :filters, %{})
    sort = Keyword.get(opts, :sort, "-date")
    page_opts = Keyword.get(opts, :page, {1, 20, nil})
    preload = Keyword.get(opts, :preload, [])

    query =
      FundingQuery.base_query()
      |> FundingQuery.filter(filters)
      |> FundingQuery.sort(sort)
      |> FundingQuery.apply_preload(preload)

    with {:ok, paginated} <- Pagination.paginate(query, page_opts, Repo) do
      {:ok, paginated}
    end
  end

  @doc """
  IDを指定して資金調達を取得する。

  ## Examples

      iex> get_funding("123e4567-e89b-12d3-a456-426614174000")
      {:ok, %Funding{}}

      iex> get_funding("invalid-id")
      {:error, :not_found}

  """
  @spec get_funding(String.t(), keyword()) :: {:ok, Funding.t()} | {:error, :not_found}
  def get_funding(id, opts \\ []) do
    preload = Keyword.get(opts, :preload, [])
    
    query = 
      FundingQuery.base_query()
      |> FundingQuery.by_id(id)
      |> FundingQuery.apply_preload(preload)

    case Repo.one(query) do
      nil -> {:error, :not_found}
      funding -> {:ok, funding}
    end
  end

  @doc """
  新規資金調達を作成する。

  ## Examples

      iex> create_funding(%{
      ...>   type: "loan",
      ...>   source: "A銀行",
      ...>   amount: "1000000",
      ...>   date: "2025-10-01",
      ...>   status: "received",
      ...>   interest_rate: "3.5",
      ...>   repayment_period: 12
      ...> })
      {:ok, %Funding{}}

  """
  @spec create_funding(funding_attrs()) :: {:ok, Funding.t()} | {:error, Ecto.Changeset.t()}
  def create_funding(attrs \\ %{}) do
    %Funding{}
    |> Funding.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  既存の資金調達を更新する。

  ## Examples

      iex> update_funding(funding, %{status: "received"})
      {:ok, %Funding{}}

  """
  @spec update_funding(Funding.t(), funding_attrs()) :: {:ok, Funding.t()} | {:error, Ecto.Changeset.t()}
  def update_funding(%Funding{} = funding, attrs) do
    funding
    |> Funding.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  資金調達を削除する。

  ## Examples

      iex> delete_funding(funding)
      {:ok, %Funding{}}

  """
  @spec delete_funding(Funding.t()) :: {:ok, Funding.t()} | {:error, Ecto.Changeset.t()}
  def delete_funding(%Funding{} = funding) do
    Repo.delete(funding)
  end

  @doc """
  資金調達のステータスを更新する。

  ## Examples

      iex> update_funding_status(funding, "received")
      {:ok, %Funding{}}

  """
  @spec update_funding_status(Funding.t(), String.t() | atom()) :: 
    {:ok, Funding.t()} | {:error, Ecto.Changeset.t()}
  def update_funding_status(%Funding{} = funding, status) do
    update_funding(funding, %{status: status})
  end

  @doc """
  特定の期間の資金調達合計を計算する。

  ## Options
  - `:from` - 開始日
  - `:to` - 終了日
  - `:type` - 資金調達タイプ
  - `:status` - ステータス

  ## Examples

      iex> calculate_total_funding(
      ...>   from: ~D[2025-01-01],
      ...>   to: ~D[2025-12-31],
      ...>   status: "received"
      ...> )
      {:ok, #Decimal<1000000>}

  """
  @spec calculate_total_funding(keyword()) :: {:ok, Decimal.t()}
  def calculate_total_funding(opts \\ []) do
    from_date = Keyword.get(opts, :from)
    to_date = Keyword.get(opts, :to)
    type = Keyword.get(opts, :type)
    status = Keyword.get(opts, :status)

    query = from(f in Funding)

    query = if from_date, do: where(query, [f], f.date >= ^from_date), else: query
    query = if to_date, do: where(query, [f], f.date <= ^to_date), else: query
    query = if type, do: where(query, [f], f.type == ^type), else: query
    query = if status, do: where(query, [f], f.status == ^status), else: query

    total = 
      query
      |> select([f], sum(f.amount))
      |> Repo.one()
      |> case do
        nil -> Decimal.new(0)
        amount -> amount
      end

    {:ok, total}
  end

  @doc """
  月次の返済額合計を計算する。

  ## Options
  - `:month` - 対象月（Date）
  - `:status` - 含めるステータス（デフォルト: received）

  ## Examples

      iex> calculate_monthly_repayments(month: ~D[2025-10-01])
      {:ok, #Decimal<50000>}

  """
  @spec calculate_monthly_repayments(keyword()) :: {:ok, Decimal.t()}
  def calculate_monthly_repayments(opts \\ []) do
    status = Keyword.get(opts, :status, :received)

    query = 
      from(f in Funding,
        where: f.type == :loan,
        where: f.status == ^status,
        where: not is_nil(f.monthly_payment),
        select: sum(f.monthly_payment)
      )

    total = Repo.one(query) || Decimal.new(0)
    {:ok, total}
  end

  @doc """
  資金調達の変更セットを作成する（バリデーション確認用）。

  ## Examples

      iex> change_funding(funding, %{status: "received"})
      #Ecto.Changeset<...>

  """
  @spec change_funding(Funding.t(), map()) :: Ecto.Changeset.t()
  def change_funding(%Funding{} = funding, attrs \\ %{}) do
    Funding.changeset(funding, attrs)
  end
end
