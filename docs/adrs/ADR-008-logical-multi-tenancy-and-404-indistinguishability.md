# ADR-008: Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability

- **Status:** Accepted
- **Date:** 2026-10-24
- **Module:** `[AUTH]`
- **Category:** Security / Architecture
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-001: Saldo Derivado Dinamicamente (`AGG` / `DATA`)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-003: Arquitetura Orientada ao Servidor (Hotwire)](../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md#4-decisões-arquiteturais-fundamentais-adrs)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-007: Stateful Session-Based Authentication with Rails has_secure_password (bcrypt) and Dual-Identifier Credentials](./ADR-007-stateful-session-authentication-with-bcrypt.md)

---

## 1. Context and Problem Statement

Sqr Finances is a reactive financial control platform where users manage sensitive financial records (bank balances, income, expenses, and recurrences). As defined in **RF-002** (`docs/PRD-001.md`), strict tenant isolation must be enforced: no user must ever be able to read, mutate, or deduce the existence of another user's financial transactions.

In web applications, authorization failures on object lookups (e.g., Insecure Direct Object References / IDOR) are commonly handled by returning `HTTP 403 Forbidden`. However, returning `403 Forbidden` leaks crucial metadata: it reveals to an attacker that an ID exists in the database and belongs to another tenant. This allows attackers to enumerate valid IDs across the system.

Furthermore, multi-tenancy can be implemented across various layers of abstraction:
1. **Database-per-tenant or Schema-per-tenant**: Extreme operational overhead with migrations across hundreds or thousands of schemas, connection pool exhaustion, and complex deployment pipelines.
2. **PostgreSQL Row-Level Security (RLS)**: Enforces isolation at the database engine level, but introduces complexity with connection pooling (Pgbouncer/Rails transaction pooling requiring `SET LOCAL app.current_user_id` on every connection checkout).
3. **ActiveRecord `default_scope` or gem-based global scoping (`acts_as_tenant`)**: Often leads to unintended leaks when `unscoped` is called elsewhere or causes subtle bugs with associations and batch jobs.

The architecture requires an idiomatic, high-performance, and verifiable pattern for logical multi-tenancy combined with an indistinguishable response policy (**Security by Indistinguishability**).

---

## 2. Decision Drivers

- **Security by Indistinguishability (RF-002)**: Prevent resource enumeration by returning `HTTP 404 Not Found` rather than `HTTP 403 Forbidden` whenever a user attempts to access a resource outside their tenant scope.
- **Explicit Association Scoping**: Enforce that queries traverse the authenticated tenant's association tree (`@user.transactions.find(...)`) rather than relying on error-prone `default_scope`.
- **Request Context Safety**: Provide a thread-safe, fiber-safe per-request tenant reference via `Current.user` (`ActiveSupport::CurrentAttributes`) that is cleanly hydrated on authenticated requests and automatically reset between requests.
- **Relational Integrity and Index Performance**: Mandate foreign keys (`user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE`) paired with tenant-leading composite B-Tree indexes (`idx_transactions_user_date` on `(user_id, occurred_at DESC)` and `idx_recurrences_user_active` on `(user_id, active)`).
- **Simplicity and Maintainability**: Keep the infrastructure lightweight without requiring multi-schema migrations or connection-session hooks.

---

## 3. Considered Options

1. **Shared-Schema Multi-Tenancy with `Current.user` Association Scoping & 404 Rescue (Chosen)**
2. **PostgreSQL Row-Level Security (RLS) via Session Variables**
3. **PostgreSQL Schema-per-Tenant (Multitenancy via Search Path)**
4. **ActiveRecord Global `default_scope` / `acts_as_tenant`**

---

## 4. Decision

We chose **shared-database, shared-schema logical multi-tenancy** anchored on `users.id`, enforced through **explicit association scoping** (`@user.transactions`), request context via **`Current.user`** (`ActiveSupport::CurrentAttributes`), and **Security by Indistinguishability** with `HTTP 404 Not Found` for cross-tenant access.

### 4.1 Request Context via `Current.user`
`Current` inherits from `ActiveSupport::CurrentAttributes`, providing an isolated thread/fiber-safe store:
```ruby
class Current < ActiveSupport::CurrentAttributes
  attribute :user
end
```
Rails automatically resets `Current` at the end of every request cycle, eliminating cross-request state leakage.

### 4.2 Central Authentication Concern & Filter
In `app/controllers/concerns/authentication.rb`:
- `require_authentication` verifies `current_user` before every controller action by default.
- Controllers or actions open to the public explicitly declare `allow_unauthenticated_access only: [...]`.
- `current_user` hydates `Current.user ||= User.find_by(id: session[:user_id])` from the secure session.

### 4.3 Security by Indistinguishability (`ActiveRecord::RecordNotFound` -> `404`)
In `app/controllers/application_controller.rb`:
```ruby
class ApplicationController < ActionController::Base
  include Authentication
  allow_browser versions: :modern

  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

  private

  def render_not_found
    head :not_found
  end
end
```
When an authenticated user attempts to access an entity belonging to another user, queries scoped to the tenant (e.g., `Current.user.transactions.find(params[:id])`) fail to find matching records within that tenant's subset and raise `ActiveRecord::RecordNotFound`. The rescue handler renders `head :not_found` (`HTTP 404 Not Found`), ensuring an attacker cannot deduce whether the resource ID exists.

### 4.4 Architectural Rule for Queries
- **Forbidden**: Global unscoped queries on tenant resources, e.g. `Transaction.find(params[:id])` or `Recurrence.find(params[:id])`.
- **Mandatory**: Scoped queries chained from the authenticated tenant, e.g. `Current.user.transactions.find(params[:id])` or `@user.transactions.where(...)`.
- **Domain Services**: As shown in `FinancialAggregationService` and `RecurrenceExecutionService`, services accept `user:` or access `recurrence.user` explicitly, never querying across tenant boundaries globally.

### 4.5 Relational Constraints & Cascade
Every tenant-owned table (`transactions`, `recurrences`) contains:
- `user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE`
- Composite indexes prefixed with `user_id` to ensure PostgreSQL queries always execute fast index range scans filtered by tenant.

---

## 5. Consequences

### Positive
- **IDOR Immunity**: Attacking arbitrary IDs returns `HTTP 404`, indistinguishable from non-existent IDs, preventing resource enumeration.
- **Zero Schema Overhead**: A single relational schema and migration pipeline for the entire application.
- **High Performance**: Tenant-leading composite indexes ensure queries never full-scan tables and are optimally partitioned at index level.
- **No Leaky Abstractions**: By avoiding `default_scope`, queries remain explicit, predictable, and fully visible during code review.
- **Hotwire & Turbo Integration**: Plays seamlessly with Turbo Frames and Streams without needing custom headers or token state.

### Negative / Trade-offs
- **Developer Discipline**: Developers must consistently chain queries from `Current.user` or `@user`. An unscoped query (`Transaction.find(...)`) could bypass tenant isolation if not caught by automated tests or code review.
- **Shared Connection Pool**: Tenants share database resources; noisy-neighbor query throttling must be managed at query optimization level.

---

## 6. Implementation Notes & Validation

- `app/models/current.rb`: Declares `Current < ActiveSupport::CurrentAttributes`.
- `app/controllers/concerns/authentication.rb`: Encapsulates session initialization, teardown, and `before_action :require_authentication`.
- `app/controllers/application_controller.rb`: Includes `Authentication` and rescues `ActiveRecord::RecordNotFound` with `head :not_found`.
- `app/controllers/sessions_controller.rb` & `registrations_controller.rb`: Handle sign in, sign up, and sign out with rate limiting.
- `spec/requests/authentication_spec.rb`: Comprehensively tests signup, dual-identifier login (`email` or `username`), logout, unauthenticated redirection, `Current.user` hydration, and verifies `HTTP 404 Not Found` on cross-tenant resource lookups (`RF-002`).

---

## 7. References

- [PRD-001: MVP de Controle Financeiro](../../prds/PRD-001-mvp-controle-financeiro-fluxo-caixa.md) - Requisito RF-002
- [HLD-001: Arquitetura Monólito Modular Hotwire](../../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md)
- [TS-T004: Autenticação de Sessão Dual, Current.user e Isolamento 404](../tech-specs/tasks/TS-T004-session-auth-and-tenant-isolation.md)
- [Draft ADR: logical-multi-tenancy-with-current-user-scoping-and-404-indistinguishability.md](./potential-adrs/must-document/AUTH/logical-multi-tenancy-with-current-user-scoping-and-404-indistinguishability.md)
