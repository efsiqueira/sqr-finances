# ADR-009: Materialized Financial Transaction Facts and Unsigned Monetary Model with Dual-Layer Invariants

- **Status:** Accepted
- **Date:** 2026-10-24
- **Module:** `[TXN]`, `[DATA]`
- **Category:** Architecture / Data Integrity
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Saldo Derivado Dinamicamente (`AGG` / `DATA`)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-002: Desacoplamento de Transações Geradas (`TXN` / `REC`)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)

---

## 1. Context and Problem Statement

Sqr Finances is a reactive financial control platform designed to provide accurate cash flow ledgers, transaction records, and real-time dynamically aggregated financial balances. Two foundational architectural decisions dictate how financial movements are structured and stored:

1. **Transaction Lifecycle and History Preservation**: In personal finance systems, recurring bills or subscriptions frequently change over time (e.g., rent increases, cancelation of streaming subscriptions). A common design error is tightly coupling transactions to their recurring rules via a foreign key (`transactions.recurrence_id`) or relying on mutable projected states. If a recurrence rule is edited or deleted, previously materialized historical transactions could be inadvertently altered, or deleting a rule could cascade into ledger deletions, violating financial auditability (**RF-006**).
2. **Monetary Representation and Sign Semantics**: Modeling monetary amounts can introduce subtle arithmetic bugs, IEEE 754 floating-point precision loss, and input ambiguities if signed numbers (`amount < 0` for expenses) are used in database storage, forms, or APIs.

A cohesive architecture is required to guarantee that transactions are modeled as independent, materialized ledger facts, and that monetary values are stored with guaranteed precision and dual-layer defense-in-depth integrity constraints.

---

## 2. Decision Drivers

- **Ledger Materialization (ADR-002 & RF-003)**: Every row in `transactions` must represent a materialized, effective financial fact (`occurred_at`) that has already impacted cash flow. Pending or projected transactions are strictly excluded from the effective ledger.
- **Historical Immutability (RF-006)**: Modifying, pausing, or deleting a recurring template (`Recurrence`) must never alter or cascade-delete historical transactions already executed.
- **Decoupled Relational Schema**: The `transactions` table must not contain a `recurrence_id` foreign key. The linkage between a recurrence execution cycle and the resulting transaction is externalized to an audit join entity (`recurrence_executions`).
- **Unsigned Fixed-Point Decimal (`NUMERIC(12, 2)`)**: Avoid IEEE 754 float rounding inaccuracies. Store amounts as strictly positive numbers (`amount > 0`), delegating direction semantics to the `transaction_type` discriminator (`income` vs. `expense`).
- **Dual-Layer Defense in Depth**: Enforce domain rules symmetrically at the application layer (`ActiveRecord` model validations) and at the database schema layer (`PostgreSQL 16 CHECK` constraints and composite indexes).
- **Composite Index Temporal Scoping**: Provide high-performance balance aggregation and timeline querying partitioned by tenant (`idx_transactions_user_date ON (user_id, occurred_at DESC)`).

---

## 3. Considered Options

### Monetary Modeling:
1. **Unsigned Fixed-Point Decimal (`NUMERIC(12, 2)`) with Type Discriminator (Chosen)**
2. **Signed Decimal (`amount < 0` for expenses, `amount > 0` for income)**
3. **Integer Cents / Minor Units (`BIGINT amount_in_cents`)**
4. **IEEE 754 Floating-Point (`FLOAT` / `DOUBLE PRECISION`)**

### Recurrence Coupling:
1. **Materialized Standalone Facts with Audit Join Table (Chosen)**
2. **Direct Foreign Key (`transactions.recurrence_id NULL REFERENCES recurrences(id)`)**
3. **Virtual/Projected Transactions on Query Time**

---

## 4. Decision

We chose to model `transactions` as **materialized, autonomous financial facts** using an **unsigned fixed-point decimal monetary representation (`NUMERIC(12, 2)`)** protected by **dual-layer invariants (ActiveRecord + PostgreSQL CHECK constraints)**.

### 4.1 Schema Definition (`transactions`)
In PostgreSQL 16:
```sql
CREATE TABLE transactions (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(120) NOT NULL,
    amount NUMERIC(12, 2) NOT NULL,
    transaction_type VARCHAR(10) NOT NULL,
    payment_method VARCHAR(20),
    occurred_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_positive_amount CHECK (amount > 0),
    CONSTRAINT chk_transaction_type CHECK (transaction_type IN ('income', 'expense')),
    CONSTRAINT chk_payment_method CHECK (
        (transaction_type = 'income' AND payment_method IS NULL) OR
        (transaction_type = 'expense' AND payment_method IS NOT NULL AND payment_method IN ('pix', 'debit', 'boleto', 'cash'))
    )
);

CREATE INDEX idx_transactions_user_date ON transactions (user_id, occurred_at DESC);
```

### 4.2 Decoupled Recurrence Materialization
- The `transactions` table contains **zero references** to `recurrences` (`recurrence_id` is absent).
- When a recurring rule triggers via `RecurrenceExecutionService`, an autonomous `Transaction` is inserted into `transactions` owned by `user_id`.
- The connection between a scheduled recurrence cycle and the materialized transaction is maintained via the `recurrence_executions` table (`recurrence_id`, `transaction_id`, `scheduled_for`).
- Deleting or altering a `Recurrence` never cascades to or mutates existing `Transaction` rows.

### 4.3 Unsigned Monetary Model and Dynamic Sign Application
- `amount` is guaranteed to be strictly positive (`amount > 0`).
- Sign semantics are applied explicitly at query time during aggregation (`FinancialAggregationService`):
```sql
SELECT
  COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END), 0) AS balance
FROM transactions
WHERE user_id = :user_id AND occurred_at <= :end_date;
```
This guarantees that UI form inputs, receipt uploads, and display components never deal with confusing double negatives (`- -R$ 50,00`).

### 4.4 Dual-Layer Domain Rules & Conditional Validation
- **Title**: Not blank, maximum 120 characters, normalized by stripping surrounding whitespace.
- **Amount**: Numeric, strictly greater than 0, formatted as fixed-point decimal.
- **Payment Method**:
  - For `expense`: Mandatory, restricted to `['pix', 'debit', 'boleto', 'cash']`.
  - For `income`: Absence enforced; any provided payment method is automatically cleared via `before_validation :clear_payment_method_for_income`.
  - Enforced in PostgreSQL via `chk_payment_method`.

---

## 5. Consequences

### Positive
- **Historical Auditability**: Editing or deleting recurring expenses (e.g. streaming subscription canceled) preserves exact financial history with zero mutation of past records.
- **Mathematical Accuracy**: `NUMERIC(12, 2)` completely eliminates IEEE 754 decimal floating-point rounding errors.
- **Data Integrity**: Database constraints (`CHECK`) ensure that even direct SQL executions, console scripts, or background workers cannot persist invalid or corrupted financial records.
- **Fast Aggregations**: The composite index `(user_id, occurred_at DESC)` ensures tenant-scoped temporal queries and balance calculations run efficiently via PostgreSQL index range scans.

### Negative / Trade-offs
- **Conditional Aggregation**: Aggregations cannot simply execute `SUM(amount)`; they must include `CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END`.
- **Constraint Synchronization**: Adding a new payment method or transaction type requires both an ActiveRecord model update and a PostgreSQL database migration updating the corresponding `CHECK` constraint.

---

## 6. Implementation Notes & Validation

- Migration: `db/migrate/20261105212500_create_transactions.rb`.
- Model: `app/models/transaction.rb` with normalizations, scopes (`in_period`, `chronological`), and helper methods (`income?`, `expense?`).
- Factory: `spec/factories/transactions.rb`.
- Unit tests: `spec/models/transaction_spec.rb` verifying all ActiveRecord validations, scopes, PostgreSQL `CHECK` constraints (positive amount, transaction type, conditional payment method), and verifying the complete absence of a `recurrence_id` column.

---

## 7. References

- [PRD-001: MVP de Controle Financeiro](../../prds/PRD-001-mvp-controle-financeiro-fluxo-caixa.md) - Requisitos RF-003 e RF-006
- [HLD-001: Arquitetura Monólito Modular Hotwire](../../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md) - ADR-001 e ADR-002
- [TS-001: Mecanismo de Movimentações, Recorrências e Agregação](../TS-001-movimentacoes-recorrencias-agregacao.md)
- [TS-T005: Migration e Model de Movimentações (Transaction)](../tech-specs/tasks/TS-T005-transaction-model-and-schema.md)
- [Draft ADR: decoupled-materialized-transaction-facts.md](./potential-adrs/must-document/TXN/decoupled-materialized-transaction-facts.md)
- [Draft ADR: unsigned-monetary-model-with-dual-layer-invariants.md](./potential-adrs/consider/TXN/unsigned-monetary-model-with-dual-layer-invariants.md)
