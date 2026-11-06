# ADR-001: Dynamic Balance Derivation and In-Database SQL Pushdown Aggregation with Bounded Temporal Window

- **Status:** Accepted
- **Date:** 2026-10-24
- **Module:** `[AGG]`, `[DATA]`
- **Category:** Architecture / Performance
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-003: Arquitetura Orientada ao Servidor (Hotwire)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)
  - [ADR-009: Materialized Financial Transaction Facts and Unsigned Monetary Model with Dual-Layer Invariants](./ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md)

---

## 1. Context and Problem Statement

In personal finance management systems, calculating and displaying cash flow metrics (total period income, total period expenses, net period result, and historical accumulated balance) is a core business requirement (**RF-007**, **RF-008**). Users expect instantaneous feedback when navigating across temporal filters (day, month, year, custom intervals) and when modifying financial entries via Hotwire Turbo Streams (**ADR-003**).

Two opposing architectural paradigms exist for managing balance state:

1. **Stateful / Static Balance Column**: Maintaining a cached `current_balance` column on the `users` table or dedicated balance snapshot tables, updated incrementally via application lifecycle callbacks or database triggers whenever a transaction is inserted, updated, or removed.
2. **Dynamic Balance Derivation (Ledger Aggregation)**: Treating the `transactions` table as the single source of truth and deriving balances and period metrics on the fly directly from recorded financial facts.

Furthermore, when dynamic calculation is chosen, application teams face critical performance questions:
- Loading full ActiveRecord collections into Ruby heap memory to compute sums (`@user.transactions.to_a.sum(&:amount)`) causes excessive garbage collection pressure, high memory consumption, and severe latency degradation as transaction history grows.
- Executing multiple separate database queries for every metric creates unnecessary connection pool roundtrips.
- Arbitrary unbounded custom date range queries can lead to unindexed wide scans and degraded database performance.

A comprehensive architectural solution is required to ensure 100% accounting determinism, eliminate concurrency anomalies between web requests and background recurrence workers, and maintain sub-100ms dashboard response times.

---

## 2. Decision Drivers

- **Zero Accounting Discrepancy (RF-008)**: The displayed cash flow metrics and accumulated balances must always reflect the exact mathematical sum of effective transactions, eliminating ledger drift.
- **Concurrency & Lock Elimination**: Omit mutable balance state on the `users` row to eliminate row-level lock contention (`SELECT ... FOR UPDATE`) and race conditions between interactive user actions (`POST /transactions`) and asynchronous recurring jobs (`RecurrenceWorker`).
- **SQL Pushdown & Minimal Ruby Memory Overhead**: Push aggregation and conditional summation directly to PostgreSQL (`COALESCE(SUM(CASE WHEN ...), 0)`), preventing the instantiation of thousands of ActiveRecord objects in Ruby heap memory during metric derivation.
- **Predictable Sub-100ms Response Times**: Accelerate index scans using the tenant-leading composite B-tree index `idx_transactions_user_date (user_id, occurred_at DESC)` and bound custom temporal filters to a maximum of 365 days (**RF-007**).
- **Immutable Domain Contract**: Encapsulate calculation results in an immutable Ruby 3.3 value object (`FinancialAggregationService::Result = Data.define(...)`) with strict `BigDecimal` precision for all monetary values.
- **Strict Tenant Boundary Scoping (RF-002 & ADR-008)**: All queries must be strictly scoped through `@user.transactions` to guarantee that multi-tenant data never leaks across tenant boundaries.

---

## 3. Considered Options

1. **Stateless Dynamic SQL Pushdown Aggregation with Bounded Temporal Window & Immutable DTO (Chosen)**
2. **Static `balance` Column on `users` Updated via ActiveRecord Callbacks**
3. **Database-Level Triggers Maintaining Materialized Balance Snapshots**
4. **In-Memory Ruby Array Summation (`@user.transactions.to_a.sum`)**
5. **Multiple Separate SQL Roundtrips per Metric (`COUNT`, `SUM(income)`, `SUM(expense)`)**

---

## 4. Decision

We chose **stateless dynamic balance derivation executed via PostgreSQL SQL pushdown aggregation**, centralized in the domain service `FinancialAggregationService`, returning an **immutable `Data.define` Value Object**.

### 4.1 Service Design & Public API
In `app/services/financial_aggregation_service.rb`:
- Stateless entry point: `FinancialAggregationService.call(user:, start_date:, end_date:)`.
- Centralized date normalization: normalizes `start_date` to `start_date.beginning_of_day` and `end_date` to `end_date.end_of_day` using application time zone settings.
- Immutable return DTO:
  ```ruby
  Result = Data.define(
    :total_income,
    :total_expense,
    :period_result,
    :accumulated_balance,
    :transactions
  )
  ```
  Built on Ruby 3.3 `Data.define`, `Result` instances are permanently frozen (`result.frozen? == true`), preventing accidental mutations in controllers or views.

### 4.2 Single-Pass In-Database SQL Pushdown
Period income and period expenses are aggregated in a single SQL query using conditional `SUM(CASE WHEN ...)` projections with `COALESCE` for null-safety:
```ruby
period_aggregates = @user.transactions
  .where(occurred_at: @start_date..@end_date)
  .select(
    "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE 0 END), 0) AS income",
    "COALESCE(SUM(CASE WHEN transaction_type = 'expense' THEN amount ELSE 0 END), 0) AS expense"
  ).take

income = period_aggregates.income.to_d
expense = period_aggregates.expense.to_d
result = income - expense
```
This guarantees that period income and expenses are computed concurrently in the database engine without allocating any intermediate `Transaction` model instances.

### 4.3 Cumulative Historical Balance (`accumulated_balance`)
The cumulative historical balance represents the net financial balance of the tenant from the beginning of time up to the end of the filtered period (`occurred_at <= @end_date`). Future transactions (`occurred_at > @end_date`) are strictly excluded:
```ruby
accumulated_balance = @user.transactions
  .where("occurred_at <= ?", @end_date)
  .select(
    "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END), 0) AS balance"
  ).take.balance.to_d
```
Direction is computed natively in PostgreSQL (`CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END`), converting unsigned positive amounts into net signed balance in fixed-point decimal arithmetic (`to_d`).

### 4.4 Chronologically Ordered Period Ledger
The period transactions are returned as an `ActiveRecord::Relation` ordered chronologically descending (`occurred_at DESC`):
```ruby
transactions = @user.transactions
  .where(occurred_at: @start_date..@end_date)
  .order(occurred_at: :desc)
```
This relation is passed to the view/Turbo Frame (`transactions_list`) for streaming and rendering.

### 4.5 Index Support and Bounded Temporal Limits
To guarantee sub-100ms response times:
1. Every aggregation query utilizes the composite B-tree index `idx_transactions_user_date ON transactions (user_id, occurred_at DESC)`, enabling efficient index range scans filtered by tenant.
2. Custom temporal filter intervals are bounded to a maximum of 365 days (12 months) at the controller and validation layer (**RF-007**), preventing pathological wide scans.

---

## 5. Consequences

### Positive Consequences
- **Total Elimination of Concurrency Anomalies**: Deleting, editing, or backfilling past transactions requires zero balance adjustments or compensations; subsequent reads immediately reflect the authoritative ledger state.
- **Zero Row Lock Contention**: No row locks on `users` or summary tables are acquired during transaction creation, enabling high-throughput concurrent writes from Sidekiq recurrence workers and user requests.
- **Low Memory & Low GC Footprint**: Aggregations are calculated natively in PostgreSQL; only the exact paginated/period transaction records are loaded as models.
- **Type Safety and Precision**: Coercion via `.to_d` ensures that all calculations avoid IEEE 754 floating-point rounding errors and strictly maintain `BigDecimal` accuracy.
- **Clean Architectural Encapsulation**: Controllers (`DashboardController`, `TransactionsController`) remain thin and delegate consolidation to `FinancialAggregationService`, rendering Turbo Streams seamlessly.

### Negative Consequences and Mitigations
- **Read-Time Scan for Accumulated Balance**: Calculating `accumulated_balance` requires scanning transactions up to `@end_date` for that tenant.
  - *Mitigation*: The composite index `idx_transactions_user_date (user_id, occurred_at DESC)` ensures efficient index range scans. For personal financial control workloads (hundreds to low thousands of transactions per user per year), latency remains well below 10-20ms.
  - *Future Scalability*: If multi-year transaction volume for high-frequency tenants eventually requires snapshotting, a monthly balance checkpointing mechanism can be transparently implemented inside `FinancialAggregationService` without altering controller or view contracts.
- **3 Coordinated SQL Queries per View Render**: A dashboard render issues 3 queries (period aggregate, accumulated balance, and period transactions).
  - *Mitigation*: All 3 queries are indexed by `(user_id, occurred_at DESC)` and execute in sub-millisecond database time.
