# ADR-010: Fan-Out Cron Scheduling Pattern for Recurring Transactions

- **Status:** Accepted
- **Date:** 2026-10-18 (Formalized: 2026-11-05)
- **Module:** `[ASYNC]`, `[REC]`
- **Category:** Architecture / Background Processing
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-002: Decoupled Generated Transactions from Recurrence Rules](./ADR-002-decoupled-generated-transactions-and-history-preservation.md)
  - [ADR-004: Database-Enforced Idempotency via RecurrenceExecution Audit Table](./ADR-004-database-enforced-idempotency-via-recurrence-execution.md)
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-006: Asynchronous Job Processing with Redis 7 and Sidekiq 7](./ADR-006-asynchronous-job-processing-with-redis-and-sidekiq.md)
  - [ADR-011: Thin Controllers with Stateless Domain Service Objects](./ADR-011-thin-controllers-with-stateless-domain-service-objects.md)

---

## 1. Context and Problem Statement

Sqr Finances provides recurring financial transaction management (**RF-004**) supporting `weekly`, `monthly`, and `yearly` periodicities. Requirement **RF-005** strictly mandates the automated, background, and idempotent generation of financial transactions (`Transaction`) for all active recurrences (`Recurrence.where(active: true)`), maintaining an audited trace via `RecurrenceExecution` (`ADR-004`).

Background jobs run on Sidekiq 7 and Redis 7 (`ADR-006`), triggered periodically by `sidekiq-cron`. When designing the periodic execution engine for recurring transactions, two contrasting architectural patterns emerge:

1. **Monolithic Sequential Sweep**: A single daily cron job iterates synchronously over all active recurrences and all pending cycles, creating database transactions and records in-process one after another.
2. **Two-Stage Fan-Out Architecture**: A lightweight cron dispatcher scans active recurrences, identifies all pending due cycles up to the reference date, and fans out fine-grained atomic jobs `(recurrence_id, target_date)` to a Sidekiq queue for parallel, isolated consumption.

Additionally, background scheduling must address critical operational realities:
- **Failure Blast Radius**: An unhandled exception or database lock on a single user's recurrence must never abort or delay the processing of other users' recurring transactions.
- **Retroactive Catch-Up**: If the worker infrastructure experiences downtime, maintenance windows, or if a user registers a recurrence with an effective start date in the past, the engine must safely detect and catch up all overdue historical cycles without skipping periods or creating duplicates.
- **Rule Lifecycle & Auto-Deactivation**: Once a recurrence passes its optional expiration boundary (`end_date < reference_date`), the rule should be automatically retired (`active: false`) to minimize index scan overhead in future daily sweeps.
- **Timezone Boundary Handling**: The daily cron executes at `00:05 UTC`. Application transactions are materialized with `occurred_at` mapped to local midday in `America/Sao_Paulo` (UTC-3), ensuring consistency with user-facing calendar day filters (`ADR-003`).

---

## 2. Decision Drivers

- **Fault Isolation & Blast Radius**: Individual cycle failures (e.g. data anomaly, validation error, localized lock contention) must remain isolated to that specific recurrence and cycle.
- **Horizontal Scalability & Parallel Processing**: Cycle generation must leverage multiple Sidekiq worker threads and processes across containers rather than bottlenecking on a single thread.
- **Self-Healing Retroactive Catch-Up (RF-005)**: The dispatcher must evaluate all pending cycles between `start_date` and the current reference date, guaranteeing that missed cycles are materialized even after worker downtime.
- **Zero Duplication Guarantee (ADR-004)**: Fan-out jobs must interface seamlessly with PostgreSQL composite unique constraints (`uq_recurrence_cycle`), tolerating duplicate job dispatches gracefully.
- **Operational Simplicity & Inspectability**: Jobs enqueued in Redis must have clear, human-readable parameters (`(recurrence_id, target_date_iso)`) visible in the Sidekiq Web UI and dead-letter queues.

---

## 3. Considered Options

### Option 1: Monolithic Sequential Batch Cron Job
- *Description*: A single `RecurrenceProcessorWorker` runs once a day, iterates through `Recurrence.active`, and creates all `Transaction` and `RecurrenceExecution` rows directly inside that job.
- *Pros*: Fewest Redis queue messages.
- *Cons*: Single point of failure: an unhandled exception halts processing for subsequent recurrences; creates long-running database transactions with elevated connection hold times; cannot distribute workload across worker threads or multi-container clusters; Sidekiq retry re-executes the entire batch from the beginning.

### Option 2: Pre-Scheduled Future Jobs in Redis Delayed Set (`Sidekiq::Client.perform_at`)
- *Description*: When a user creates or updates a recurrence, pre-enqueue jobs in Redis for the next N months or years using `perform_at`.
- *Pros*: No daily cron scanner needed.
- *Cons*: Bloats Redis memory with thousands of future jobs; requires complex cancellation, invalidation, and rescheduling logic whenever a user edits, pauses, or deletes a recurrence; highly fragile to past date retroactivity and calendar boundary drift.

### Option 3: Two-Stage Fan-Out Dispatcher and Consumer Pattern (Chosen)
- *Description*:
  1. **Stage 1 (Dispatcher)**: `RecurrenceSchedulerWorker` runs daily at `00:05 UTC` via Sidekiq Cron. It invokes `RecurrenceProcessorService.call(reference_date: Date.current)`, which scans `Recurrence.active.find_each`, computes overdue cycles up to `reference_date`, excludes already-recorded cycles (`RecurrenceExecution`), and fans out individual `RecurrenceWorker.perform_async(recurrence.id, target_date.iso8601)` jobs. It then automatically deactivates expired rules (`recurrence.update!(active: false)` when `end_date < reference_date`).
  2. **Stage 2 (Consumer)**: `RecurrenceWorker` processes each `(recurrence_id, target_date_iso)` tuple independently by delegating to `RecurrenceExecutionService.call(recurrence: recurrence, target_date: target_date)`, executing the atomic transaction and PostgreSQL-backed idempotency check (`ADR-004`).
- *Pros*: Complete fault isolation; parallel consumption across worker concurrency pool; built-in retroactive catch-up; lightweight dispatcher; clean lifecycle deactivation.
- *Cons*: Higher volume of Sidekiq queue messages during the daily sweep.

---

## 4. Decision

We chose **Option 3: Two-Stage Fan-Out Dispatcher and Consumer Pattern** with **Sidekiq Cron** and **Sidekiq Workers**.

### 4.1 Dispatcher Topology (`RecurrenceSchedulerWorker` & `RecurrenceProcessorService`)

1. **Schedule Configuration (`config/schedule.yml`)**:
   ```yaml
   recurrence_scheduler:
     cron: "5 0 * * * UTC"
     class: "RecurrenceSchedulerWorker"
     queue: "default"
     description: "Varredura diária de regras de recorrência ativas e fan-out de ciclos elegíveis"
   ```
2. **Scheduler Worker (`app/workers/recurrence_scheduler_worker.rb`)**:
   ```ruby
   class RecurrenceSchedulerWorker
     include Sidekiq::Job
     sidekiq_options queue: :default, retry: 3

     def perform
       RecurrenceProcessorService.call(reference_date: Date.current)
     end
   end
   ```
3. **Orchestrator Service (`app/services/recurrence_processor_service.rb`)**:
   - Queries `Recurrence.active.find_each` (excluding paused and soft-deleted rules).
   - Computes candidate cycle dates starting at `start_date` using ActiveSupport date arithmetic:
     - `weekly`: `start_date + step.weeks`
     - `monthly`: `start_date + step.months` (preserving month-end anchors, e.g. Jan 31 -> Feb 28 -> Mar 31)
     - `yearly`: `start_date + step.years` (preserving leap-year anchors)
   - Restricts cycle evaluation to `limit_date = [recurrence.end_date, @reference_date].compact.min`.
   - Compares candidate dates against already-executed cycles in `recurrence.recurrence_executions.pluck(:scheduled_for).to_set`.
   - Fans out one `RecurrenceWorker.perform_async(recurrence.id, target_date.iso8601)` per eligible pending date.
   - Automatically marks expired rules as inactive: `recurrence.update!(active: false)` if `recurrence.end_date.present? && recurrence.end_date < @reference_date`.

### 4.2 Consumer Topology (`RecurrenceWorker` & `RecurrenceExecutionService`)

1. **Worker Contract (`app/workers/recurrence_worker.rb`)**:
   ```ruby
   class RecurrenceWorker
     include Sidekiq::Job
     sidekiq_options queue: :default, retry: 5

     def perform(recurrence_id, target_date_iso)
       recurrence = Recurrence.find_by(id: recurrence_id)
       return unless recurrence

       RecurrenceExecutionService.call(
         recurrence: recurrence,
         target_date: Date.iso8601(target_date_iso)
       )
     end
   end
   ```
2. **Atomic Execution & Relational Idempotency (`RecurrenceExecutionService`)**:
   - Encapsulates transaction creation and execution registration inside `ActiveRecord::Base.transaction`.
   - Reliably catches `ActiveRecord::RecordNotUnique` (`ADR-004`) to handle accidental re-deliveries or concurrency races without errors or orphaned records.

---

## 5. Consequences

### Positive
- **Fault Isolation**: A failure in one recurrence cycle does not stop or abort processing for any other recurrence or user.
- **Horizontal Scalability**: Thousands of cycle jobs can be consumed in parallel across any number of Sidekiq worker threads or containers.
- **Retroactive Catch-Up**: Automatically catches up missed cycles if the background process was down or paused, ensuring financial completeness.
- **Idempotency Protection**: Fully integrated with the relational unique constraint (`ADR-004`), providing defense-in-depth against duplicate execution.
- **Predictable Month-End Arithmetic**: Anchoring calculations to `start_date + step.months` avoids compounding drift for 31st-of-month and end-of-February dates.
- **Automated Lifecycle Maintenance**: Expired recurrences are deactivated automatically, preventing perpetual queries against defunct rules.

### Negative / Trade-offs
- **Redis Queue Message Volume**: Instead of 1 monolithic job, the queue receives N messages where N is the total count of pending cycles. Redis 7 and Sidekiq easily handle tens of thousands of lightweight job payloads with minimal latency.
- **Asynchronous Eventual Consistency**: There is a brief lag (seconds) between `00:05 UTC` cron triggering and the final worker finishing execution.

---

## 6. Implementation Notes & Validation

- **Files Created**:
  - `app/services/recurrence_processor_service.rb`
  - `app/workers/recurrence_scheduler_worker.rb`
  - `app/workers/recurrence_worker.rb`
  - `config/schedule.yml`
  - `spec/services/recurrence_processor_service_spec.rb`
  - `spec/workers/recurrence_scheduler_worker_spec.rb`
  - `spec/workers/recurrence_worker_spec.rb`
- **Validation**:
  - `spec/services/recurrence_processor_service_spec.rb`: Validated weekly, monthly (including month-end rollover e.g. 31/01 -> 28/02 -> 31/03), and yearly frequencies, retroactive catch-up, exclusion of existing executions, scoping guards (`active: false`, soft-deleted), and auto-deactivation of expired rules.
  - `spec/workers/recurrence_scheduler_worker_spec.rb`: Validated queue configuration (`:default`), retry policy (3), and delegation to `RecurrenceProcessorService`.
  - `spec/workers/recurrence_worker_spec.rb`: Validated queue configuration (`:default`), retry policy (5), safe handling of missing records, and inline end-to-end execution through `RecurrenceExecutionService`.
  - Full test suite passing with 0 failures and 100% RuboCop compliance.

---

## 7. References

- [PRD-001: MVP de Controle Financeiro](../../prds/PRD-001-mvp-controle-financeiro-fluxo-caixa.md) - Requisitos RF-004 e RF-005
- [HLD-001: Arquitetura Monólito Modular Hotwire](../../hlds/HLD-001-arquitetura-monolito-modular-hotwire.md) - Seção 4 (ADRs) e Seção 5 (Topologia Assíncrona)
- [TS-001: Mecanismo de Movimentações, Recorrências e Agregação](../tech-specs/TS-001-movimentacoes-recorrencias-agregacao.md) - Seção 4
- [TS-T010: Implementação do RecurrenceProcessorService e Sidekiq Workers de Recorrência](../tech-specs/tasks/TS-T010-recurrence-processor-and-workers.md)
- [Draft ADR: fan-out-cron-scheduling-for-recurring-transactions.md](./potential-adrs/consider/ASYNC/fan-out-cron-scheduling-for-recurring-transactions.md)
