# ADR-002: Decoupled Generated Transactions from Recurrence Rules and Historical Ledger Preservation

- **Status:** Accepted
- **Date:** 2026-10-18 (Formalized: 2026-11-05)
- **Module:** `[REC]`, `[TXN]`, `[DATA]`
- **Category:** Architecture / Data Integrity
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Saldo Derivado Dinamicamente (`AGG` / `DATA`)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)
  - [ADR-009: Materialized Financial Transaction Facts and Unsigned Monetary Model](./ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md)

---

## 1. Context and Problem Statement

In personal financial management systems, recurring movements (such as monthly rent, salaries, streaming subscriptions, and recurring bills) represent future expectations governed by scheduling rules (`Recurrence`). Conversely, effective financial movements (`Transaction`) represent historical, materialized accounting facts that have actually occurred on cash flow.

A critical design dilemma arises regarding how recurring rules interact with materialized ledger records:
1. **Dynamic Virtual Projection vs. Physical Materialization**: Should recurring events only exist virtually and be dynamically projected into the future/past during query time, or should they be physically materialized as individual records in the `transactions` table when their scheduled execution date arrives?
2. **Coupling and Retroactive Propagation**: If recurring rules are directly linked to transactions via a foreign key (`transactions.recurrence_id`), subsequent updates to a recurring rule (such as an increase in rent or change of payment method) risk retroactively altering past materialized records. Furthermore, deleting a recurring rule might cascade into the deletion of historical transactions, violating financial auditability and ledger immutability (**RF-006**).
3. **Execution Audit Preservation**: When a recurring rule is canceled or deleted, how can the system ensure that past cycles are never re-executed (idempotency) and that technical audit logs are preserved?

---

## 2. Decision Drivers

- **Historical Ledger Immutability (RF-006)**: Modifying, pausing, or deleting a recurring template rule must only affect future cycles. Historical transactions already generated must remain permanently immutable and intact.
- **Relational Schema Decoupling**: The effective cash flow ledger (`transactions`) must remain pure and free from recurring rule foreign keys (`recurrence_id` is excluded from `transactions`).
- **Simplicity and Uniformity of Financial Aggregation (ADR-001)**: The financial consolidation engine (`FinancialAggregationService`) must be able to compute periods and balances by running single, uniform SQL queries over `transactions` without needing to dynamically join or evaluate recurring rules.
- **Auditability and Execution Idempotency**: Traceability between a recurrence rule and the transaction it generated must be preserved in a dedicated audit entity (`recurrence_executions`) to prevent duplicate executions for the same cycle.
- **Lifecycle Integrity via Soft Deletion**: Deleting a recurrence rule must not physically purge records from the database, preventing accidental loss of execution history while removing inactive rules from operational query scopes.

---

## 3. Considered Options

### Approach 1: Virtual / Projected Transactions on Query Time
- *Description*: Recurrence rules are not materialized as transactions; instead, reporting queries dynamically calculate and merge virtual projected dates into the transactions query.
- *Pros*: Zero storage overhead for future/past recurrent items; updating a rule immediately changes all occurrences.
- *Cons*: Catastrophic for accounting immutability (modifying rent alters past months); makes SQL aggregations (`SUM`, `GROUP BY`, pagination) extremely complex and slow; fails to capture ad-hoc manual adjustments to individual historical payments.

### Approach 2: Direct Nullable Foreign Key (`transactions.recurrence_id`)
- *Description*: Transactions contain a nullable foreign key `recurrence_id REFERENCES recurrences(id)`.
- *Pros*: Simple one-to-many relationship.
- *Cons*: Editing a transaction's date or amount can desynchronize recurrence idempotency; deleting a recurrence requires `ON DELETE SET NULL` (erasing traceability) or risks cascading deletion (`ON DELETE CASCADE`), which would destroy historical ledger facts; couples the core ledger to recurrence domain mechanics.

### Approach 3: Decoupled Materialization with Audit Join Table and Soft Deletion (Chosen)
- *Description*: `transactions` has no `recurrence_id` column. When a recurrence cycle triggers, attributes (`title`, `amount`, `transaction_type`, `payment_method`) are snapshotted and materialized as an autonomous row in `transactions`. The execution fact is recorded in a technical join table `recurrence_executions (recurrence_id, transaction_id, scheduled_for)`. Recurrence rules implement soft-delete (`deleted_at`, `active = false`).
- *Pros*: Guarantees historical immutability; simplifies ledger queries; provides strict idempotency via unique constraints; preserves full audit trail upon rule deletion.
- *Cons*: Dual-entity write path inside an atomic database transaction during cycle execution; soft-delete scope filtering required on recurrence queries.

---

## 4. Decision

We chose **Approach 3: Decoupled Materialization with Audit Join Table and Soft Deletion**.

### 4.1 Autonomous Ledger Materialization
- The `transactions` table maintains **no foreign key column** to `recurrences`.
- When `RecurrenceExecutionService` executes a due recurrence rule:
  1. An independent `Transaction` record is created with the current snapshot of attributes (`title`, `amount`, `transaction_type`, `payment_method`) and `occurred_at`.
  2. A linking row is created in `recurrence_executions` associating `recurrence_id`, `transaction_id`, and `scheduled_for`.
- Once created, a `Transaction` is a first-class, standalone financial fact. The user may update or delete individual past transactions without affecting the recurring rule or any other cycle.

### 4.2 Recurrence Lifecycle and Soft Deletion
To respect **RF-006** and preserve auditability:
- The `recurrences` table contains `active` (boolean, default `true`) and `deleted_at` (`TIMESTAMP WITH TIME ZONE`, nullable).
- Rule deletion is implemented as **soft deletion** (`#soft_delete!`):
  - Sets `active = false` and `deleted_at = Time.current`.
  - Removes the recurrence from active scheduling queries (`Recurrence.active`) and un-deleted listings (`Recurrence.not_deleted`).
  - The physical row is preserved in `recurrences`, ensuring that associated `recurrence_executions` audit records remain fully intact.
- The `Recurrence` model declares `has_many :recurrence_executions, dependent: :restrict_with_exception` to prevent accidental hard deletes from destroying execution history.

### 4.3 Database Schema and Partial Indexing
```sql
CREATE TABLE recurrences (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(120) NOT NULL,
    amount NUMERIC(12, 2) NOT NULL,
    transaction_type VARCHAR(10) NOT NULL,
    payment_method VARCHAR(20),
    frequency VARCHAR(15) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_rec_amount CHECK (amount > 0),
    CONSTRAINT chk_rec_transaction_type CHECK (transaction_type IN ('income', 'expense')),
    CONSTRAINT chk_rec_frequency CHECK (frequency IN ('weekly', 'monthly', 'yearly')),
    CONSTRAINT chk_rec_payment_method CHECK (
        (transaction_type = 'income' AND payment_method IS NULL) OR
        (transaction_type = 'expense' AND payment_method IS NOT NULL AND payment_method IN ('pix', 'debit', 'boleto', 'cash'))
    ),
    CONSTRAINT chk_rec_dates CHECK (end_date IS NULL OR end_date >= start_date)
);

-- Partial index for high-performance scheduling queries filtering out soft-deleted records:
CREATE INDEX idx_recurrences_user_active ON recurrences (user_id, active)
WHERE deleted_at IS NULL;
```

---

## 5. Consequences

### Positive
- **Guaranteed Accounting Immutability**: Changes to recurrence rules (such as subscription price hikes or payment method updates) never retroactively modify past ledger transactions.
- **Audit Trail Preservation**: Deleting a recurrence soft-deletes the rule, leaving historical transactions in `transactions` and past executions in `recurrence_executions`.
- **Query Optimization**: Background job schedulers query only active, un-deleted recurrences utilizing the partial index `idx_recurrences_user_active`, avoiding table scans.
- **Ledger Purity**: Financial calculations in `FinancialAggregationService` operate exclusively over `transactions` without complex joins to recurrence configurations.

### Negative / Trade-offs
- **No Automatic Retroactive Updates**: If a user corrects a typographical error in a recurrence rule, past generated transactions do not automatically reflect the change; the user must edit past transactions individually if desired.
- **Dual Entity Write on Execution**: Scheduling execution requires an atomic database transaction inserting both `Transaction` and `RecurrenceExecution`.

---

## 6. Implementation Notes & Validation

- Migration: `db/migrate/20261105220000_create_recurrences.rb`.
- Model: `app/models/recurrence.rb` with validations, lifecycle scopes (`.not_deleted`, `.active`), `#deleted?`, and `#soft_delete!`.
- Service: `app/services/recurrence_execution_service.rb` materializing independent `Transaction` instances and recording executions in `recurrence_executions` to guarantee accounting ledger decoupling and history preservation (`RF-006`).
- Factory: `spec/factories/recurrences.rb`.
- Unit tests:
  - `spec/models/recurrence_spec.rb` verifying all validations, lifecycle scopes, soft-delete mechanics, and PostgreSQL `CHECK` constraints (`chk_rec_amount`, `chk_rec_transaction_type`, `chk_rec_frequency`, `chk_rec_payment_method`, `chk_rec_dates`).
  - `spec/services/recurrence_execution_service_spec.rb` verifying that modifications or soft deletion of recurrence rules do not alter previously materialized transactions.
- Architectural alignment: Settles the schema modeling discrepancy between early diagrams and authoritative monolithic design specs, confirming `transactions` has no `recurrence_id`.

---

## 7. References

- [PRD-001: MVP de Controle Financeiro](../../prds/PRD-001-mvp-controle-financeiro-fluxo-caixa.md) - Requisitos RF-004 e RF-006
- [HLD-001: Arquitetura Monólito Modular Hotwire](../../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md) - ADR-002
- [TS-001: Mecanismo de Movimentações, Recorrências e Agregação](../TS-001-movimentacoes-recorrencias-agregacao.md)
- [TS-T006: Migration e Model de Recorrências (Recurrence)](../tech-specs/tasks/TS-T006-recurrence-model-and-soft-delete.md)
- [TS-T009: Implementação do RecurrenceExecutionService](../tech-specs/tasks/TS-T009-recurrence-execution-service.md)
- [Draft ADR: decoupled-generated-transactions-from-recurrence-rules.md](./potential-adrs/must-document/REC/decoupled-generated-transactions-from-recurrence-rules.md)
