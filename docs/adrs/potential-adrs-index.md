# Potential ADRs Index

## Analysis Progress
### Analyzed Modules
- **WEB**: Web & Reactive UI Layer - 2026-10-18 - 1 high, 1 medium ADRs
- **AUTH**: Identity & Multi-Tenant Access - 2026-10-18 - 2 high, 0 medium ADRs
- **TXN**: Effective Transactions Management - 2026-10-18 - 1 high, 1 medium ADRs
- **AGG**: Financial Consolidation & Dashboard Aggregation - 2026-10-18 - 1 high, 1 medium ADRs
- **REC**: Recurrence Engine & Idempotent Execution - 2026-10-18 - 2 high, 0 medium ADRs
- **ASYNC**: Background Scheduling & Workers - 2026-10-18 - 1 high, 1 medium ADRs
- **DATA**: Relational Persistence & Schema Integrity - 2026-10-18 - 1 high, 0 medium ADRs

### Pending Analysis
*(None — All 7 mapped modules have been analyzed)*

---

## High Priority ADRs (`must-document/`)

### Module: WEB
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Server-Driven Reactive UI with Rails 8 and Hotwire | Architecture / Technology | 150 | [Formal ADR](../adrs/ADR-003-server-driven-reactive-ui-with-rails-8-and-hotwire.md) | Formalized (ADR-003) |

### Module: AUTH
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Logical Multi-Tenancy via Current.user Association Scoping and HTTP 404 Indistinguishability | Security | 145 | [Formal ADR](../adrs/ADR-008-logical-multi-tenancy-and-404-indistinguishability.md) | Formalized (ADR-008) |
| Stateful Session-Based Authentication with Rails has_secure_password (bcrypt) and Dual-Identifier Credentials | Security | 120 | [Formal ADR](../adrs/ADR-007-stateful-session-authentication-with-bcrypt.md) | Formalized (ADR-007) |

### Module: TXN
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Decoupled Materialized Financial Transaction Facts | Architecture | 135 | [Formal ADR](../adrs/ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md) | Formalized (ADR-009) |

### Module: AGG
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Dynamic Balance Derivation Without Static Balance State | Architecture | 135 | [Formal ADR](../adrs/ADR-001-dynamic-balance-derivation-and-sql-pushdown.md) | Formalized (ADR-001) |

### Module: REC
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Decoupling Generated Transactions from Recurrence Rules | Architecture | 125 | [Formal ADR](../adrs/ADR-002-decoupled-generated-transactions-and-history-preservation.md) | Formalized (ADR-002) |
| Database-Enforced Idempotency via RecurrenceExecution Audit Table | Architecture | 125 | [Formal ADR](../adrs/ADR-004-database-enforced-idempotency-via-recurrence-execution.md) | Formalized (ADR-004) |

### Module: ASYNC
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Asynchronous Job Processing with Redis 7 and Sidekiq 7 | Technology | 130 | [Formal ADR](../adrs/ADR-006-asynchronous-job-processing-with-redis-and-sidekiq.md) | Formalized (ADR-006) |

### Module: DATA
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| PostgreSQL 16 as Authoritative ACID Datastore with Defense-in-Depth CHECK Constraints and Composite Indexing | Technology / Architecture / Performance | 150 | [Formal ADR](../adrs/ADR-005-postgresql-16-authoritative-acid-datastore.md) | Formalized (ADR-005) |

---

## Medium Priority ADRs (`consider/`)

### Module: WEB
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Thin Controllers with Stateless Domain Service Objects | Architecture | 75 | [Formal ADR](../adrs/ADR-011-thin-controllers-with-stateless-domain-service-objects.md) | Formalized (ADR-011) |

### Module: TXN
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Unsigned Fixed-Point Monetary Model with Dual-Layer Invariant Enforcement | Architecture | 95 | [Formal ADR](../adrs/ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md) | Formalized (ADR-009) |

### Module: AGG
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| In-Database SQL Pushdown Aggregation with Bounded Temporal Window | Performance | 90 | [Formal ADR](../adrs/ADR-001-dynamic-balance-derivation-and-sql-pushdown.md) | Formalized (ADR-001) |

### Module: ASYNC
| Title | Category | Score | File | Status |
|-------|----------|-------|------|--------|
| Fan-Out Cron Scheduling Pattern for Recurring Transactions | Architecture | 95 | [Formal ADR](../adrs/ADR-010-fan-out-cron-scheduling-for-recurring-transactions.md) | Formalized (ADR-010) |

---

## Summary
- **High Priority (`must-document/`)**: 9 ADRs
- **Medium Priority (`consider/`)**: 4 ADRs
- **Total**: 13 Potential ADRs
- **Modules Analyzed**: 7 of 7 (`WEB`, `AUTH`, `TXN`, `AGG`, `REC`, `ASYNC`, `DATA`)
