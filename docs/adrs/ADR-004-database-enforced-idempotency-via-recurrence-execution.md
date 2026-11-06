# ADR-004: Database-Enforced Idempotency via RecurrenceExecution Audit Table

- **Status:** Accepted
- **Date:** 2026-10-18 (Formalized: 2026-11-05)
- **Module:** `[REC]`, `[ASYNC]`, `[DATA]`, `[TXN]`
- **Category:** Architecture / Concurrency
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Dynamic Balance Derivation and SQL Pushdown](./ADR-001-dynamic-balance-derivation-and-sql-pushdown.md)
  - [ADR-002: Decoupled Generated Transactions from Recurrence Rules](./ADR-002-decoupled-generated-transactions-and-history-preservation.md)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-006: Asynchronous Job Processing with Redis 7 and Sidekiq 7](./ADR-006-asynchronous-job-processing-with-redis-and-sidekiq.md)
  - [ADR-009: Materialized Financial Transaction Facts and Unsigned Monetary Model](./ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md)

---

## 1. Context and Problem Statement

The recurrence engine (`[REC]`) in Sqr Finances automates the generation of financial transactions (`Transaction`) from periodic scheduling rules (`Recurrence`). Recurring transaction materialization is driven asynchronously by background workers (`RecurrenceSchedulerWorker` and `RecurrenceWorker`) running on Sidekiq and Redis.

Sidekiq operates under **at-least-once delivery semantics**. In distributed systems, worker retries due to network partitions, transient database timeouts, Redis disconnections, process termination (SIGKILL / deployments), or overlapping cron triggers can cause the exact same execution payload `(recurrence_id, target_date)` to be processed multiple times, either concurrently by parallel worker threads or sequentially across retry intervals.

Product requirement **RF-005** strictly mandates that the duplication rate for recurring transactions must be zero (*"Taxa de duplicidade na geração de transações recorrentes é estritamente zero"*). Furthermore, requirement **RF-006** demands accounting history preservation: modifying or deleting a recurrence rule or manually deleting an individual generated transaction must never cause past cycles to be re-executed or historical audit traces to be lost.

A robust concurrency control and idempotency architecture was required to prevent duplicate postings under all failure modes without introducing distributed lock complexity.

---

## 2. Decision Drivers

- **Strict Zero Duplication Rate (RF-005)**: No race condition, retry, or overlapping schedule may ever create two financial transactions for the same recurrence cycle.
- **ACID Authoritative Enforcement (ADR-005)**: Concurrency guarantees must rely on mathematical database guarantees rather than application-level locks with arbitrary timeouts.
- **Decoupled Ledger Design (ADR-002)**: The core financial facts table (`transactions`) must remain decoupled from recurrence rules (`recurrence_id` must not be a foreign key column on `transactions`).
- **Resilience to User Edits**: If a user updates the date (`occurred_at`) or amount of a generated transaction, the system must not lose track of which cycle generated it or falsely re-run the cycle.
- **Audit Preservation on Manual Deletions (RF-006)**: If a user deletes an individual generated transaction, the recurrence cycle must remain flagged as executed so background jobs do not re-generate the deleted transaction on subsequent sweeps.
- **Simplicity and Reliability**: Avoid third-party commercial gems or complex distributed locking mechanisms (e.g., Redlock) that introduce lock lease expiration failure modes.

---

## 3. Considered Options

### Option 1: Distributed Locks via Redis (Redlock / Sidekiq Unique Jobs)
- *Description*: Acquire an exclusive distributed lock on Redis keyed on `recurrence:#{recurrence_id}:#{date}` before processing each cycle.
- *Pros*: Prevents duplicate jobs from running if locks are held.
- *Cons*: Lock TTL expirations during slow database queries or GC pauses allow split-brain execution; network blips can cause false duplicate runs; introduces Redis as a source of transactional truth (violating ADR-005); requires commercial plugins or complex Lua script implementations.

### Option 2: Application-Level Pre-Check (`SELECT` before `INSERT`)
- *Description*: The worker queries the database (`if RecurrenceExecution.exists?(...)`) before inserting a transaction.
- *Pros*: Simple to write.
- *Cons*: Vulnerable to Time-of-Check to Time-of-Use (TOCTOU) race conditions. If two worker threads execute the `SELECT` query concurrently before either commits, both will evaluate to `false` and insert duplicate transactions.

### Option 3: Unique Constraint Directly on `transactions (recurrence_id, occurred_at)`
- *Description*: Add `recurrence_id` to `transactions` and place a unique index on `(recurrence_id, occurred_at)`.
- *Pros*: Enforced by the relational database.
- *Cons*: Directly couples `transactions` to `recurrences` (violating ADR-002); `occurred_at` is a timestamp with time zone editable by the user, meaning changing the transaction time breaks idempotency; deleting a transaction removes the uniqueness row, causing the background worker to re-create the deleted transaction on the next sweep.

### Option 4: Database-Enforced Idempotency via Dedicated `recurrence_executions` Audit Table (Chosen)
- *Description*: Maintain a dedicated technical audit and idempotency table `recurrence_executions` with a composite unique index on `(recurrence_id, scheduled_for: DATE)`. Materialization of the `Transaction` and `RecurrenceExecution` occurs within an atomic ACID database transaction. Any duplicate attempt violates the constraint and is rescued as an optimistic no-op (`rescue ActiveRecord::RecordNotUnique`).
- *Pros*: Mathematical ACID certainty; zero duplication rate; preserves execution audit history independently of user actions on transactions; handles concurrent races and sequential retries uniformly.
- *Cons*: Dual-entity write path during cycle execution; consumes an aborted sequence ID on rare race conditions.

---

## 4. Decision

We chose **Option 4: Database-Enforced Idempotency via Dedicated `recurrence_executions` Audit Table**.

### 4.1 Relational Schema and Constraints

The `recurrence_executions` table is created in PostgreSQL 16 with the following schema:

```sql
CREATE TABLE recurrence_executions (
    id BIGSERIAL PRIMARY KEY,
    recurrence_id BIGINT NOT NULL REFERENCES recurrences(id) ON DELETE RESTRICT,
    transaction_id BIGINT REFERENCES transactions(id) ON DELETE SET NULL,
    scheduled_for DATE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_recurrence_cycle UNIQUE (recurrence_id, scheduled_for)
);

CREATE INDEX index_recurrence_executions_on_recurrence_id ON recurrence_executions (recurrence_id);
CREATE INDEX index_recurrence_executions_on_transaction_id ON recurrence_executions (transaction_id);
```

Key schema architectural decisions:
1. **Composite Unique Index (`uq_recurrence_cycle`)**:
   `UNIQUE (recurrence_id, scheduled_for)` guarantees that at most one execution record can ever exist for a given recurrence rule and scheduled cycle date (`DATE`), regardless of concurrency or retries.
2. **Immutable Cycle Identifier (`scheduled_for`)**:
   The date represents the nominal recurrence cycle date (e.g. `2026-11-01`), unaffected by the generated transaction's exact timestamp or subsequent user edits to `occurred_at`.
3. **Hard Delete Block on Recurrence (`ON DELETE RESTRICT`)**:
   `recurrence_id` uses `ON DELETE RESTRICT`. A recurrence rule with execution history cannot be physically removed from the database, enforcing the soft-delete policy (`#soft_delete!`) mandated by ADR-002.
4. **Preservation of Executed Cycle on Transaction Deletion (`ON DELETE SET NULL`)**:
   `transaction_id` is nullable with `ON DELETE SET NULL`. If a user manually deletes a generated transaction from their ledger, the `recurrence_execution` record remains in the database with `transaction_id = NULL`. This prevents `RecurrenceSchedulerWorker` from re-generating the transaction, honoring user intent while retaining the audit log.

### 4.2 Atomic Execution and Optimistic Exception Handling

In `RecurrenceExecutionService`, transaction generation and idempotency registration execute inside a single atomic database transaction:

```ruby
class RecurrenceExecutionService
  def self.call(recurrence:, target_date:)
    new(recurrence, target_date).call
  end

  def initialize(recurrence, target_date)
    @recurrence = recurrence
    @target_date = target_date
  end

  def call
    ActiveRecord::Base.transaction do
      transaction = @recurrence.user.transactions.create!(
        title: @recurrence.title,
        amount: @recurrence.amount,
        transaction_type: @recurrence.transaction_type,
        payment_method: @recurrence.payment_method,
        occurred_at: @target_date.in_time_zone.middle_of_day
      )

      RecurrenceExecution.create!(
        recurrence: @recurrence,
        transaction: transaction,
        scheduled_for: @target_date
      )
    end
  rescue ActiveRecord::RecordNotUnique
    Rails.logger.info("Recurrence ##{@recurrence.id} for #{@target_date} already executed.")
    nil
  end
end
```

When a duplicate execution is attempted (either concurrently by two workers or sequentially by a retry):
1. PostgreSQL rejects the second `RecurrenceExecution.create!` statement with a unique constraint violation on `uq_recurrence_cycle`.
2. The entire `ActiveRecord::Base.transaction` block rolls back, automatically undoing the `transactions.create!` insertion.
3. `RecurrenceExecutionService` rescues `ActiveRecord::RecordNotUnique`, logs an informational message, and returns `nil`.
4. The Sidekiq worker treats the job as completed successfully, terminating further retries.

---

## 5. Consequences

### Positive
- **Guaranteed Zero Duplication**: Eliminates race conditions across multiple worker threads and processes via PostgreSQL ACID unique constraints.
- **Clean Failure Recovery**: At-least-once Sidekiq retries are inherently safe and self-healing.
- **Auditability and History Preservation**: Every execution cycle is permanently recorded with exact nominal dates and timestamps.
- **Protection Against User Ledger Mutations**:
  - Editing a generated transaction does not alter `scheduled_for`.
  - Deleting a generated transaction leaves the audit record intact (`transaction_id = NULL`), preventing unwanted regeneration.
- **Architectural Decoupling**: Preserves the purity of the `transactions` table without requiring recurrence foreign keys.

### Negative / Trade-offs
- **Aborted Sequence Numbers**: Aborted duplicate inserts consume a sequence ID in PostgreSQL (`transactions_id_seq`), which is normal behavior in relational databases and harmless with 64-bit `BIGSERIAL` keys.
- **Dual Entity Write**: Execution requires writing two rows within an atomic transaction.

---

## 6. Implementation Notes & Validation

- Migration: `db/migrate/20261105223000_create_recurrence_executions.rb` defining the table, foreign keys (`ON DELETE RESTRICT`, `ON DELETE SET NULL`), and `uq_recurrence_cycle`.
- Model: `app/models/recurrence_execution.rb` with associations (`belongs_to :recurrence`, `belongs_to :financial_transaction`), validations, and `.chronological` scope.
- Service: `app/services/recurrence_execution_service.rb` orchestrating atomic transaction materialization and execution registration inside `ActiveRecord::Base.transaction`, capturing `ActiveRecord::RecordNotUnique` and duplicate validation errors to enforce zero duplication (`RF-005`).
- Factory: `spec/factories/recurrence_executions.rb`.
- Unit tests:
  - `spec/models/recurrence_execution_spec.rb` verifying model validations, chronological scoping, database unique constraint violation handling, and foreign key behaviors (`ON DELETE SET NULL`, `ON DELETE RESTRICT`).
  - `spec/services/recurrence_execution_service_spec.rb` verifying successful materialization, strict idempotency across duplicate calls, audit preservation upon transaction deletion, ledger immutability (`RF-006`), and state guards.

---

## 7. References

- [PRD-001: MVP de Controle Financeiro](../../prds/PRD-001-mvp-controle-financeiro-fluxo-caixa.md) - Requisitos RF-005 e RF-006
- [HLD-001: Arquitetura Monólito Modular Hotwire](../../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md) - ADR-004
- [TS-001: Mecanismo de Movimentações, Recorrências e Agregação](../TS-001-movimentacoes-recorrencias-agregacao.md) - DDL e Seção 2.3
- [TS-T007: Migration e Model de Execuções de Recorrência](../tech-specs/tasks/TS-T007-recurrence-execution-audit-model.md)
- [TS-T009: Implementação do RecurrenceExecutionService](../tech-specs/tasks/TS-T009-recurrence-execution-service.md)
- [Draft ADR: database-enforced-idempotency-via-recurrence-execution.md](./potential-adrs/must-document/REC/database-enforced-idempotency-via-recurrence-execution.md)
