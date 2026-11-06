# ADR-003: Server-Driven Reactive UI with Rails 8 and Hotwire

- **Status:** Accepted
- **Date:** 2026-10-18
- **Module:** `[WEB]`
- **Category:** Architecture / Technology
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Dynamic Balance Derivation and In-Database SQL Pushdown Aggregation](./ADR-001-dynamic-balance-derivation-and-sql-pushdown.md)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-007: Stateful Session-Based Authentication with Rails has_secure_password (bcrypt)](./ADR-007-stateful-session-authentication-with-bcrypt.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)
  - [ADR-009: Materialized Financial Transaction Facts and Unsigned Monetary Model](./ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md)

---

## 1. Context and Problem Statement

Personal finance management applications require high interactivity and low-latency user feedback. When users navigate temporal ranges (day, month, year, custom) or execute ledger mutations (creating, updating, or deleting income and expense transactions), they expect instantaneous visual updates without jarring full-page browser reloads (**RF-007**, **RF-008**).

Historically, web engineering teams addressed reactive requirements by building decoupled **Single-Page Applications (SPAs)** using frontend JavaScript frameworks (such as React, Vue, or Angular) coupled to backend JSON REST or GraphQL APIs. However, in the context of Sqr Finances, this dual-stack architecture introduces severe engineering trade-offs:
1. **Duplicated Business Logic & Validation Invariants**: Financial validation rules (monetary precision, valid transaction types, payment method restrictions for expenses) must be written and synchronized across both frontend schemas (TypeScript/Zod) and backend domain models (ActiveRecord).
2. **State Synchronization and Ledger Drift**: Managing optimistic balance recalculations on the client leads to financial rounding discrepancies and edge-case drift between client-side state stores and authoritative PostgreSQL calculations.
3. **Elevated Operational & Cognitive Overhead**: Separate build pipelines, bundle managers, state management libraries, client-side routing, and versioned JSON serialization layers (Jbuilder/ActiveModelSerializers) dramatically increase codebase complexity and maintenance costs for a lean engineering team.

Sqr Finances requires an architectural model that delivers modern, reactive, single-page-like UX while preserving the simplicity, single-source-of-truth integrity, and speed of Ruby on Rails.

---

## 2. Decision Drivers

- **Single Authoritative Source of Truth**: Financial metrics, validation rules, and temporal range resolution must be computed exclusively by the server and relational database (PostgreSQL 16), eliminating client-side ledger drift.
- **Sub-100ms Perceived Latency**: Page transitions and mutations must avoid full-page browser refreshes and stylesheet/script re-evaluations.
- **Architectural Simplicity**: Avoid the complexity of maintaining separate frontend and backend repositories, duplicated state stores, and intermediate JSON serialization schemas.
- **Strict Component Isolation**: Partition the primary financial dashboard into deterministic, well-bounded UI regions that can update independently or in coordinated atomic operations.
- **Accessible HTML-First Foundation**: Progressive enhancement where standard form posts and link navigations work predictably, enhanced transparently by modern browser capabilities.

---

## 3. Considered Options

1. **Server-Driven Reactive UI with Rails 8 and Hotwire (Chosen)**
2. **Decoupled Single-Page Application (React/Next.js or Vue) + Rails JSON API**
3. **Traditional Server-Rendered Multi-Page Application (MPA) with Full Reloads**

---

## 4. Decision

We chose a **Server-Driven Reactive UI architecture** utilizing **Ruby on Rails 8.0** and the **Hotwire** suite (**Turbo Drive, Turbo Frames, Turbo Streams, and Stimulus JS**), completely eschewing a decoupled SPA frontend and a separate JSON serialization API layer.

The Rails server serves as the sole authoritative renderer of HTML over HTTPS (`text/html` and `text/vnd.turbo-stream.html`).

### 4.1 Canonical Turbo Frame Scoping

The primary dashboard interface (`app/views/dashboard/index.html.erb`) is partitioned into three canonical, isolated Turbo Frame boundaries:

1. **`dashboard_metrics`**:
   - Container: `<%= turbo_frame_tag "dashboard_metrics" do %>`
   - Partial: `app/views/dashboard/_metrics.html.erb`
   - Scope: Houses the four key financial indicators (Consolidated Period Income, Consolidated Period Expense, Net Period Result, and Cumulative Historical Balance).
2. **`transaction_form_container`**:
   - Container: `<%= turbo_frame_tag "transaction_form_container" do %>`
   - Scope: Houses the rapid transaction entry form modal or inline panel for new/editing entries.
3. **`transactions_list`**:
   - Container: `<%= turbo_frame_tag "transactions_list" do %>`
   - Partial: `app/views/transactions/_list.html.erb`
   - Scope: Displays the chronological ledger filtered by the active period, containing `<tbody id="transactions_table_body">` with modular `transactions/row` partials.

### 4.2 Temporal Filtering and State Resolution via `PeriodFilterable`

Temporal filtering across `day`, `month`, `year`, and `custom` intervals is encapsulated in the controller concern `PeriodFilterable`:
- Resolves `[start_date, end_date, period]` deterministically.
- Persists user preferences seamlessly in `session[:dashboard_period]`, `session[:dashboard_start_date]`, and `session[:dashboard_end_date]`.
- Enforces business rule **RF-007**: custom intervals are bounded to a maximum of 365 days (`MAX_CUSTOM_DAYS = 365`), automatically clamping ranges that exceed this limit and displaying a non-blocking warning without failing the request.
- Invokes `FinancialAggregationService.call` with tenant-scoped bounds, leveraging PostgreSQL SQL pushdown aggregation (`ADR-001`).

### 4.3 Multi-Target Atomic Turbo Stream Mutations

For write operations (`POST /transactions`, `PATCH /transactions/:id`, `DELETE /transactions/:id`), the `TransactionsController` responds with a `text/vnd.turbo-stream.html` payload that executes multiple coordinated DOM mutations in a single HTTP response:

1. **Transaction Creation (`app/views/transactions/create.turbo_stream.erb`)**:
```erb
<%= turbo_stream.remove "empty_transactions_row" %>
<%= turbo_stream.prepend "transactions_table_body", partial: "transactions/row", locals: { transaction: @transaction } %>
<%= turbo_stream.replace "dashboard_metrics", partial: "dashboard/metrics", locals: { metrics: @metrics } %>
<%= turbo_stream.update "transaction_form_container", partial: "transactions/form", locals: { transaction: Current.user.transactions.new(occurred_at: Time.current, transaction_type: "expense") } %>
```
This guarantees that:
- Any placeholder empty state is removed immediately.
- The new transaction row is prepended to the table body.
- The four dashboard metrics cards are updated with freshly recomputed aggregates.
- The creation form inside `transaction_form_container` is reset without client-side state orchestration.

2. **Transaction Update (`app/views/transactions/update.turbo_stream.erb`)**:
```erb
<%= turbo_stream.replace dom_id(@transaction), partial: "transactions/row", locals: { transaction: @transaction } %>
<%= turbo_stream.replace "dashboard_metrics", partial: "dashboard/metrics", locals: { metrics: @metrics } %>
```
Replaces the updated table row in-place and refreshes all aggregate balance metrics.

3. **Transaction Deletion (`app/views/transactions/destroy.turbo_stream.erb`)**:
```erb
<%= turbo_stream.remove dom_id(@transaction) %>
<%= turbo_stream.replace "dashboard_metrics", partial: "dashboard/metrics", locals: { metrics: @metrics } %>
```
Atomically strips the deleted row from the DOM and recalculates the balance cards for the active period.

### 4.4 Boundary Between Hotwire and Stimulus JS

JavaScript is strictly confined to transient, behavior-only enhancements via Stimulus controllers:
- **Hotwire handles**: All data retrieval, rendering, DOM replacement, and validation state.
- **Stimulus handles**: Local client-side UI behaviors only. Specifically, `app/javascript/controllers/transaction_type_controller.js` manages toggling the visibility and disabled state of the `payment_method` wrapper and input based on `transaction_type` select (`expense` vs `income`):
```javascript
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["typeSelect", "paymentMethodWrapper", "paymentMethodInput"]

  connect() {
    this.toggle()
  }

  toggle() {
    const isExpense = this.typeSelectTarget.value === "expense"
    this.paymentMethodWrapperTarget.classList.toggle("hidden", !isExpense)
    this.paymentMethodInputTarget.disabled = !isExpense
    if (!isExpense) {
      this.paymentMethodInputTarget.value = ""
    }
  }
}
```

### 4.5 Validation Feedback and Error Handling

When transactional validations fail on write operations, the controller responds with `status: :unprocessable_entity` (HTTP 422), and Turbo re-renders the targeted Turbo Frame or stream containing localized ActiveModel validation errors, preserving user input and maintaining clean accessibility.

---

## 5. Consequences

### Positive Consequences
- **Zero Contract Drift**: Eliminates the need to maintain OpenAPI/Swagger specs, TypeScript interfaces, and synchronized validation rules across client and server.
- **Accurate Financial Calculations**: Monetary calculations, rounding, and balances are always executed in Ruby/PostgreSQL with `BigDecimal` precision, avoiding JavaScript floating-point errors.
- **Massively Simplified Tooling**: Standard Rails asset pipeline (Propshaft, Importmap, Tailwind CSS) with zero node/npm build complexity in production.
- **High Productivity**: Features spanning views, controllers, and domain models are developed within a single coherent codebase.

### Negative Consequences and Mitigations
- **Disconnected/Offline Mode Not Supported**: Requires active network connectivity for all mutations and filter updates.
  - *Mitigation*: Personal financial ledger management is inherently centralized and cloud-backed; offline operation is not a requirement of the MVP.
- **Coupling of UI to Rails Server**: Cannot directly reuse backend view endpoints for native mobile apps without an adapter.
  - *Mitigation*: If mobile apps are introduced in future phases, Rails 8 supports Hotwire Native (Strada / Turbo Native), allowing web views and native navigation to bridge seamlessly with minimal code modifications.
