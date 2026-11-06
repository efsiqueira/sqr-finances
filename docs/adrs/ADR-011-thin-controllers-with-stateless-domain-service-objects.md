# ADR-011: Thin Controllers with Stateless Domain Service Objects and Immutable DTOs

- **Status:** Accepted
- **Date:** 2026-10-24
- **Module:** `[WEB]`
- **Category:** Architecture
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Dynamic Balance Derivation and SQL Pushdown](./ADR-001-dynamic-balance-derivation-and-sql-pushdown.md)
  - [ADR-002: Decoupled Generated Transactions and History Preservation](./ADR-002-decoupled-generated-transactions-and-history-preservation.md)
  - [ADR-006: Asynchronous Job Processing with Redis and Sidekiq](./ADR-006-asynchronous-job-processing-with-redis-and-sidekiq.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)

---

## 1. Context and Problem Statement

Sqr Finances is a reactive financial control monolith built with Ruby on Rails 8 and Hotwire (`[WEB]`). It integrates transactional ledger management (`[TXN]`), recurring scheduling (`[REC]`), and real-time balance consolidation (`[AGG]`).

In standard Rails applications, architectural anti-patterns frequently emerge:
1. **Fat Controllers**: Controllers accumulate responsibility for session management, tenant scoping, SQL query building, cross-model transactions, external notifications, and view format negotiation. This tightly couples business logic to `ActionController` HTTP request context, preventing identical business workflows from being triggered by asynchronous Sidekiq workers (`[ASYNC]`) or CLI tasks.
2. **Fat Models**: Dumping business workflows and multi-entity coordination into ActiveRecord models bloats domain entities with callbacks, state mutations, and presentation concerns, compromising cohesive model validations.
3. **Lazy-Loading Leaks in Views**: Passing raw or unbounded ActiveRecord relations directly into view templates frequently leads to accidental N+1 queries during template rendering and uncontrolled database load.

The platform requires a clear, maintainable architectural boundary separating HTTP transport concerns from core domain orchestration and financial calculations.

---

## 2. Decision Drivers

- **Single Responsibility Principle (SRP)**: Restrict Rails `ActionController` classes strictly to HTTP transport concerns (session authentication, tenant scoping via `Current.user`, parameter sanitization, and view rendering).
- **Domain Reusability**: Ensure domain operations (such as recurrence execution and financial aggregations) can be executed identically by synchronous HTTP controllers and asynchronous Sidekiq workers without duplicating logic.
- **Stateless Domain Service Interface**: Standardize domain workflows on uniform, stateless service objects that provide an intuitive `.call(...)` entry point.
- **Data Encapsulation and Immutable DTOs**: Transfer consolidated domain calculation results to controllers and views using immutable Ruby 3.3 `Data.define` Value Objects to prevent state mutation and view-layer N+1 queries.
- **Tenant Isolation (ADR-008)**: Ensure all controller actions scope resource access through `Current.user` associations, returning `HTTP 404 Not Found` for cross-tenant attempts.
- **Pragmatic Single-Entity Operations**: Allow standard, simple CRUD operations that affect a single model (such as `RecurrencesController` managing recurrence rules) to interface directly with tenant-scoped ActiveRecord associations without unnecessary service overhead.

---

## 3. Considered Options

1. **Thin Controllers with Stateless Domain Service Objects & `Data.define` DTOs (Chosen)**
2. **Traditional Rails Fat Models / ActiveModel Callbacks**
3. **Heavyweight Command / Query Responsibility Segregation (CQRS) & Event Sourcing**
4. **Rails Interactor / Trailblazer Operations Framework**

---

## 4. Decision

We chose **Thin Controllers with Stateless Domain Service Objects and Immutable DTOs**.

### 4.1 Boundary of Responsibilities

| Component | Layer | Scope of Responsibility |
|:---|:---|:---|
| **ActionControllers** (`DashboardController`, `TransactionsController`, `RecurrencesController`) | `[WEB]` (HTTP Transport) | • Session authentication (`require_authentication`)<br>• Tenant resolution via `Current.user`<br>• Parameter filtering and sanitization (`params.require(...)`)<br>• Direct CRUD on simple single-model associations<br>• Selection of response format (HTML redirect vs. Turbo Stream) |
| **Domain Services** (`FinancialAggregationService`, `RecurrenceExecutionService`) | `[AGG]`, `[REC]` (Core Domain) | • Multi-step business workflows and calculations<br>• In-database SQL pushdown aggregation<br>• Idempotent transaction generation<br>• Transaction management (`ActiveRecord::Base.transaction`) |
| **Value Object DTOs** (`FinancialAggregationService::Result`) | `[AGG]` (Interface Contract) | • Immutable data containers (`Data.define`)<br>• Encapsulate calculated financial figures without database connection references |
| **ActiveRecord Models** (`User`, `Transaction`, `Recurrence`, `RecurrenceExecution`) | `[DATA]` (Persistence & Schema Invariants) | • Association definitions (`belongs_to`, `has_many`)<br>• Integrity validations and data normalization<br>• Scopes (`not_deleted`, `active`, `chronological`)<br>• Logical deletion lifecycle (`soft_delete!`) |

### 4.2 Standard Service Object Pattern

Domain services are implemented as stateless Ruby classes providing a class-level `.call(...)` constructor delegation:

```ruby
class FinancialAggregationService
  Result = Data.define(
    :total_income,
    :total_expense,
    :period_result,
    :accumulated_balance,
    :transactions
  )

  def self.call(user:, start_date:, end_date:)
    new(user: user, start_date: start_date, end_date: end_date).call
  end

  def initialize(user:, start_date:, end_date:)
    @user = user
    @start_date = start_date
    @end_date = end_date
  end

  def call
    # SQL pushdown calculation and return immutable Result DTO
  end
end
```

### 4.3 Pragmatic Single-Model CRUD in Controllers

When a controller operation constitutes standard, single-entity lifecycle management without complex cross-module orchestration, the controller interacts directly with `Current.user` associations:

```ruby
class RecurrencesController < ApplicationController
  before_action :set_recurrence, only: %i[edit update destroy toggle_active]

  def index
    @recurrences = Current.user.recurrences.not_deleted.order(created_at: :desc)
    @recurrence = Current.user.recurrences.new(...)
  end

  def create
    @recurrence = Current.user.recurrences.new(recurrence_params)
    if @recurrence.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to recurrences_path, notice: "Regra de recorrência criada." }
      end
    else
      @recurrences = Current.user.recurrences.not_deleted.order(created_at: :desc)
      respond_to do |format|
        format.turbo_stream { render :index, status: :unprocessable_entity, formats: [ :html ] }
        format.html { render :index, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @recurrence.soft_delete!
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to recurrences_path, status: :see_other, notice: "Regra de recorrência removida." }
    end
  end

  private

  def set_recurrence
    @recurrence = Current.user.recurrences.not_deleted.find(params[:id])
  end
end
```

This avoids unnecessary indirection and "service object bloat" for basic CRUD operations, while strictly preserving tenant boundaries and soft-delete scopes.

---

## 5. Consequences

### Positive
- **Clear Separation of Concerns**: Controllers remain small (< 100 lines), readable, and focused purely on HTTP request/response lifecycles.
- **Headless Domain Reuse**: Domain services (`RecurrenceExecutionService`, `FinancialAggregationService`) can be invoked identically from HTTP controllers, Sidekiq background jobs, or test suites.
- **View Safety and Performance**: Immutable DTOs (`Data.define`) prevent views from making out-of-band queries or modifying domain model state during rendering.
- **Testability**: Service objects are tested in isolation with fast unit specs (`spec/services/`), while controllers are verified through end-to-end request specs (`spec/requests/`).

### Negative
- **Additional Abstractions**: Requires engineers to distinguish between simple CRUD (ActiveRecord directly in controller) and multi-entity workflows (Domain Services).

### Risks & Mitigations
- **Inconsistent Service Conventions**: Developers might implement varying method signatures. *Mitigation*: Strictly enforce the `.call(...)` class method interface pattern across all domain services.
- **Accidental Tenant Leaks**: Invoking services without tenant boundaries. *Mitigation*: Service signatures require explicit `user:` parameters, and controllers strictly resolve objects via `Current.user`.

---

## 6. Validation and Evidence

- `app/controllers/recurrences_controller.rb`: Demonstrates thin controller design with scoped queries, Turbo Stream negotiation, and direct model lifecycle delegation (`soft_delete!`).
- `app/services/financial_aggregation_service.rb`: Implements the stateless `.call` pattern returning `Data.define` Value Object DTOs.
- `spec/requests/recurrences_spec.rb`: Validates multi-tenant isolation, CRUD lifecycle, and Turbo Stream responses.
