# Checklist de Execução das Tasks - MVP Sqr Finance

Este documento consolida o acompanhamento operacional e o status de implementação de todas as tarefas técnicas do MVP do **Sqr Finance**, organizadas em conformidade com o backlog em [TASKS-001: Backlog do MVP](../../backlog/TASKS-001-mvp-controle-financeiro.md) e as especificações técnicas em `docs/tech-specs/tasks/`.

---

## 1. Visão Geral do Progresso

- **Progresso Global:** `14 / 14 tasks (100%)`
- **Tasks Concluídas:** 14 (`T-001` a `T-014`)
- **Tasks Desbloqueadas / Prontas para Execução:** 0
- **Tasks Bloqueadas por Dependências:** 0

### Legenda de Status
- 🟢 `[x]` **Concluída / PR Aberto:** Tarefa implementada, testes e linting validados, ADR formalizada e Pull Request aberto.
- 🟡 `[ ]` **Pronta para Iniciar:** Dependências satisfeitas, aguardando início do desenvolvimento ou merge prévio.
- 🔴 `[ ]` **Bloqueada:** Depende da conclusão/merge de tarefas anteriores.

---

## 2. Matriz Resumo de Acompanhamento

| ID | Status | Tech Spec | Título | Branch | Dependência | ADR Relacionada |
|:---:|:---:|---|---|---|---|---|
| `T-001` | 🟢 Concluída | [TS-T001](./TS-T001-bootstrap-rails-docker-rspec.md) | Bootstrap Rails 8, Docker Compose & Suíte RSpec | `chore/T-001-bootstrap-rails-docker-rspec` | Nenhuma | `ADR-005` (Formalizada) |
| `T-002` | 🟢 Concluída | [TS-T002](./TS-T002-setup-sidekiq-cron-redis.md) | Configuração do Sidekiq 7, Sidekiq Cron & Redis Queue | `chore/T-002-setup-sidekiq-cron-redis` | `T-001` | `ADR-006` (Formalizada) |
| `T-003` | 🟢 Concluída | [TS-T003](./TS-T003-user-model-and-migration.md) | Migration & Model User (Credenciais Únicas & Bcrypt) | `feat/T-003-user-model-and-migration` | `T-001` | `ADR-007` (Formalizada) |
| `T-004` | 🟢 Concluída | [TS-T004](./TS-T004-session-auth-and-tenant-isolation.md) | Autenticação Dual, Current.user & Isolamento 404 | `feat/T-004-session-auth-and-tenant-isolation` | `T-003` | `ADR-008` (Formalizada) |
| `T-005` | 🟢 Concluída | [TS-T005](./TS-T005-transaction-model-and-schema.md) | Migration & Model Transaction (Constraints & Índice) | `feat/T-005-transaction-model-and-schema` | `T-003` | `ADR-009` (Formalizada) |
| `T-006` | 🟢 Concluída | [TS-T006](./TS-T006-recurrence-model-and-soft-delete.md) | Migration & Model Recurrence (Soft-Delete) | `feat/T-006-recurrence-model-and-soft-delete` | `T-003` | `ADR-002` (Formalizada) |
| `T-007` | 🟢 Concluída | [TS-T007](./TS-T007-recurrence-execution-audit-model.md) | Migration & Model RecurrenceExecution (Idempotência) | `feat/T-007-recurrence-execution-audit-model` | `T-005, T-006` | `ADR-004` (Formalizada) |
| `T-008` | 🟢 Concluída | [TS-T008](./TS-T008-financial-aggregation-service.md) | FinancialAggregationService (SQL Pushdown) | `feat/T-008-financial-aggregation-service` | `T-005` | `ADR-001` (Formalizada) |
| `T-009` | 🟢 Concluída | [TS-T009](./TS-T009-recurrence-execution-service.md) | RecurrenceExecutionService (Materialização Atômica) | `feat/T-009-recurrence-execution-service` | `T-007` | `ADR-004` / `ADR-002` |
| `T-010` | 🟢 Concluída | [TS-T010](./TS-T010-recurrence-processor-and-workers.md) | RecurrenceProcessorService & Workers Sidekiq | `feat/T-010-recurrence-processor-and-workers` | `T-002, T-009` | `ADR-010` (Formalizada) |
| `T-011` | 🟢 Concluída | [TS-T011](./TS-T011-dashboard-temporal-filters-hotwire.md) | Dashboard & Filtros com Turbo Frames (RF-007, RF-008) | `feat/T-011-dashboard-temporal-filters-hotwire` | `T-004, T-008` | `ADR-003` (Formalizada) |
| `T-012` | 🟢 Concluída | [TS-T012](./TS-T012-reactive-transactions-crud-hotwire.md) | CRUD Reativo de Transações Hotwire (RF-002, RF-003) | `feat/T-012-reactive-transactions-crud-hotwire` | `T-011` | `ADR-003` |
| `T-013` | 🟢 Concluída | [TS-T013](./TS-T013-recurrences-crud-and-lifecycle-ui.md) | CRUD Reativo & Gestão de Recorrências (RF-004, RF-006) | `feat/T-013-recurrences-crud-and-lifecycle-ui` | `T-004, T-006` | `ADR-011` (Formalizada) |
| `T-014` | 🟢 Concluída | [TS-T014](./TS-T014-observabilidade-telemetria-posthog-lograge.md) | Observabilidade, Telemetria & Product Analytics (PostHog & Lograge) | `feat/T-014-observabilidade-telemetria-posthog-lograge` | `T-004, T-012, T-013` | `ADR-012` (Formalizada) |
| `T-015` | 🟢 Concluída | [TS-T015](./TS-T015-correcao-layout-botoes-status-recorrencias.md) | Correção de Layout dos Botões e Status nas Recorrências | `fix/T-015-correcao-layout-botoes-status-recorrencias` | `T-013` | N/A (Bugfix UI) |

---

## 3. Fluxo de Dependências por Ondas (Kanban)

```mermaid
flowchart TD
    subgraph Onda1["Onda 1: Fundação (Concluída - PR Aberto)"]
        T001["T-001: Bootstrap Rails 8 + Docker + RSpec\n[PR Aberto]"]
    end

    subgraph Onda2["Onda 2: Infra Assíncrona & Identidade Base (Prontas)"]
        T002["T-002: Setup Sidekiq 7 + Cron"]
        T003["T-003: Model & Migration User"]
    end

    subgraph Onda3["Onda 3: Segurança & Core Models"]
        T004["T-004: Auth Sessão + Isolamento 404"]
        T005["T-005: Model & Migration Transaction"]
        T006["T-006: Model & Migration Recurrence"]
    end

    subgraph Onda4["Onda 4: Auditoria, Agregação & UI Recorrências"]
        T007["T-007: Model & Migration RecurrenceExecution"]
        T008["T-008: FinancialAggregationService"]
        T013["T-013: CRUD & UI de Recorrências"]
    end

    subgraph Onda5["Onda 5: Motor de Recorrência & Dashboard"]
        T009["T-009: RecurrenceExecutionService"]
        T011["T-011: Dashboard & Filtros Turbo Frames"]
    end

    subgraph Onda6["Onda 6: Fatias Verticais Finais"]
        T010["T-010: RecurrenceProcessorService + Workers"]
        T012["T-012: CRUD Reativo de Transações Hotwire"]
    end

    T001 --> T002
    T001 --> T003

    T003 --> T004
    T003 --> T005
    T003 --> T006

    T005 --> T007
    T006 --> T007
    T005 --> T008
    T004 --> T013
    T006 --> T013

    T007 --> T009
    T004 --> T011
    T008 --> T011

    T002 --> T010
    T009 --> T010
    T011 --> T012
```

---

## 4. Checklist Detalhado das Tasks

### Onda 1: Fundação

#### [x] `T-001`: Bootstrap Rails 8, Docker Compose (PostgreSQL 16 + Redis 7) e Suíte RSpec
- **Status:** 🟢 **Concluída com PR Aberto**
- **Tech Spec:** [TS-T001-bootstrap-rails-docker-rspec.md](./TS-T001-bootstrap-rails-docker-rspec.md)
- **Branch:** `chore/T-001-bootstrap-rails-docker-rspec`
- **Dependência:** Nenhuma
- **ADR Formalizada:** [ADR-005: PostgreSQL 16 as Authoritative ACID Datastore](../../adrs/ADR-005-postgresql-16-authoritative-acid-datastore.md)
- **Definition of Done (DoD):**
  - [x] `docker compose up -d` sobe `postgres` e `redis` com status `healthy`.
  - [x] `bin/rails db:prepare` cria os bancos `sqr_finances_development` e `sqr_finances_test`.
  - [x] `bundle exec rspec` executa e passa sem erros (`spec/requests/healthcheck_spec.rb`).
  - [x] `bundle exec rubocop` executa com 0 ofensas.
  - [x] Formalizada a `ADR-005` em `docs/adrs/ADR-005-postgresql-16-authoritative-acid-datastore.md`.
  - [x] Pull Request aberto a partir da branch `chore/T-001-bootstrap-rails-docker-rspec`.

---

### Onda 2: Infraestrutura Assíncrona & Identidade Base

#### [x] `T-002`: Configuração do Sidekiq 7, Sidekiq Cron e Redis Queue
- **Status:** 🟢 **Concluída (Mergeada na master)**
- **Tech Spec:** [TS-T002-setup-sidekiq-cron-redis.md](./TS-T002-setup-sidekiq-cron-redis.md)
- **Branch:** `chore/T-002-setup-sidekiq-cron-redis`
- **Dependência:** `T-001`
- **ADR Formalizada:** [ADR-006: Asynchronous Job Processing with Redis 7, Sidekiq 7 and Sidekiq Cron](../../adrs/ADR-006-asynchronous-job-processing-with-redis-and-sidekiq.md)
- **Pull Request:** [PR #2](https://github.com/efsiqueira/sqr-finances/pull/2)
- **Definition of Done (DoD):**
  - [x] `bundle install` instala `sidekiq` e `sidekiq-cron`.
  - [x] `config/initializers/sidekiq.rb`, `config/sidekiq.yml` e `config/schedule.yml` criados.
  - [x] `Procfile.dev` atualizado com o processo `worker`.
  - [x] `bundle exec rspec spec/config/sidekiq_config_spec.rb` passa com sucesso.
  - [x] `bundle exec rubocop` com 0 ofensas.
  - [x] Formalizar a `ADR-006` em `docs/adrs/`.
  - [x] Pull Request aberto a partir da branch `chore/T-002-setup-sidekiq-cron-redis`.

#### [x] `T-003`: Migration e Model de Usuário (User) com Credenciais Únicas e Bcrypt
- **Status:** 🟢 **Concluída**
- **Tech Spec:** [TS-T003-user-model-and-migration.md](./TS-T003-user-model-and-migration.md)
- **Branch:** `feat/T-003-user-model-and-migration`
- **Dependência:** `T-001`
- **ADR Formalizada:** [ADR-007: Stateful Session-Based Authentication with Rails has_secure_password (bcrypt) and Dual-Identifier Credentials](../../adrs/ADR-007-stateful-session-authentication-with-bcrypt.md)
- **Pull Request:** [PR #3](https://github.com/efsiqueira/sqr-finances/pull/3)
- **Definition of Done (DoD):**
  - [x] Migration executada e refletida em `db/schema.rb` (tabela `users` com unicidade de e-mail e username).
  - [x] Model `User` com `has_secure_password`, normalização de login e `.authenticate_by_login`.
  - [x] `bundle exec rspec spec/models/user_spec.rb` passa com 100% dos cenários verdes.
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Formalizar a `ADR-007` em `docs/adrs/`.
  - [x] Pull Request aberto a partir da branch `feat/T-003-user-model-and-migration`.

---

### Onda 3: Segurança & Core Models

#### [ ] `T-004`: Autenticação de Sessão Dual (Email/Username), Current.user e Isolamento 404
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T004-session-auth-and-tenant-isolation.md](./TS-T004-session-auth-and-tenant-isolation.md)
- **Branch:** `feat/T-004-session-auth-and-tenant-isolation`
- **Dependência:** `T-003`
- **ADR a Formalizar:** `docs/adrs/ADR-008-logical-multi-tenancy-and-404-indistinguishability.md`
- **Definition of Done (DoD):**
  - [ ] Fluxos de cadastro (`RegistrationsController`), login dual (`SessionsController`) e logout funcionais.
  - [ ] `Current.user` hidratado automaticamente em requisições autenticadas via `Authentication` concern.
  - [ ] `ActiveRecord::RecordNotFound` tratado com resposta indistinguível `404 Not Found`.
  - [ ] `bundle exec rspec spec/requests/authentication_spec.rb` passa com 0 falhas.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-008` em `docs/adrs/`.

#### [ ] `T-005`: Migration e Model de Movimentações (Transaction) com Constraints CHECK e Índice Temporal
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T005-transaction-model-and-schema.md](./TS-T005-transaction-model-and-schema.md)
- **Branch:** `feat/T-005-transaction-model-and-schema`
- **Dependência:** `T-003`
- **ADR a Formalizar:** `docs/adrs/ADR-009-materialized-transaction-facts-and-unsigned-monetary-model.md`
- **Definition of Done (DoD):**
  - [ ] Migration de `transactions` executada com índice composto `(user_id, occurred_at DESC)` e 3 `CHECK` constraints (`chk_positive_amount`, `chk_transaction_type`, `chk_payment_method`).
  - [ ] Model `Transaction` com validações espelhadas e precisão de duas casas decimais.
  - [ ] `bundle exec rspec spec/models/transaction_spec.rb` passa integralmente.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-009` em `docs/adrs/`.

#### [ ] `T-006`: Migration e Model de Recorrências (Recurrence) com Soft-Delete e Constraints Simétricas
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T006-recurrence-model-and-soft-delete.md](./TS-T006-recurrence-model-and-soft-delete.md)
- **Branch:** `feat/T-006-recurrence-model-and-soft-delete`
- **Dependência:** `T-003`
- **ADR a Formalizar:** `docs/adrs/ADR-002-decoupled-generated-transactions-and-history-preservation.md`
- **Definition of Done (DoD):**
  - [ ] Migration de `recurrences` executada com `deleted_at`, índice parcial `WHERE deleted_at IS NULL` e 5 constraints `CHECK`.
  - [ ] Model `Recurrence` implementado com escopos de ciclo de vida e método `soft_delete!`.
  - [ ] `bundle exec rspec spec/models/recurrence_spec.rb` passa com 0 falhas.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-002` em `docs/adrs/`.

---

### Onda 4: Auditoria, Agregação & UI de Recorrências

#### [ ] `T-007`: Migration e Model de Execuções de Recorrência (RecurrenceExecution) com Chave de Idempotência
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T007-recurrence-execution-audit-model.md](./TS-T007-recurrence-execution-audit-model.md)
- **Branch:** `feat/T-007-recurrence-execution-audit-model`
- **Dependência:** `T-005, T-006`
- **ADR a Formalizar:** `docs/adrs/ADR-004-database-enforced-idempotency-via-recurrence-execution.md`
- **Definition of Done (DoD):**
  - [ ] Migration de `recurrence_executions` executada com índice único `uq_recurrence_cycle (recurrence_id, scheduled_for)`.
  - [ ] Foreign keys configuradas: `ON DELETE RESTRICT` para recurrence e `ON DELETE SET NULL` para transaction.
  - [ ] `bundle exec rspec spec/models/recurrence_execution_spec.rb` passa com 0 falhas.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-004` em `docs/adrs/`.

#### [ ] `T-008`: Implementação do FinancialAggregationService (Consolidação SQL Pushdown)
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T008-financial-aggregation-service.md](./TS-T008-financial-aggregation-service.md)
- **Branch:** `feat/T-008-financial-aggregation-service`
- **Dependência:** `T-005`
- **ADR a Formalizar:** `docs/adrs/ADR-001-dynamic-balance-derivation-and-sql-pushdown.md`
- **Definition of Done (DoD):**
  - [ ] `app/services/financial_aggregation_service.rb` implementado retornando DTO imutável `Result` (`Data.define`).
  - [ ] Agregação de `total_income`, `total_expense`, `period_result` e `accumulated_balance` delegada ao PostgreSQL.
  - [ ] `bundle exec rspec spec/services/financial_aggregation_service_spec.rb` passa com 100% dos cenários.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-001` em `docs/adrs/`.

#### [x] `T-013`: CRUD Reativo e Gestão de Ciclo de Vida de Recorrências (RF-004, RF-006)
- **Status:** 🟢 **Concluída**
- **Tech Spec:** [TS-T013-recurrences-crud-and-lifecycle-ui.md](./TS-T013-recurrences-crud-and-lifecycle-ui.md)
- **Branch:** `feat/T-013-recurrences-crud-and-lifecycle-ui`
- **Dependência:** `T-004, T-006`
- **ADR a Formalizar:** `docs/adrs/ADR-011-thin-controllers-with-stateless-domain-service-objects.md`
- **Definition of Done (DoD):**
  - [x] `RecurrencesController`, rotas e views Hotwire implementadas sobre `Current.user.recurrences.not_deleted`.
  - [x] Pausa/reativação e soft delete preservando histórico sem afetar transações passadas.
  - [x] `bundle exec rspec spec/requests/recurrences_spec.rb` passa com 0 falhas (incluindo isolamento 404).
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Formalizar a `ADR-011` em `docs/adrs/`.

---

### Onda 5: Motor de Recorrência & Dashboard

#### [x] `T-009`: Implementação do RecurrenceExecutionService (Materialização Atômica e Idempotente)
- **Status:** 🟢 **Concluída**
- **Tech Spec:** [TS-T009-recurrence-execution-service.md](./TS-T009-recurrence-execution-service.md)
- **Branch:** `feat/T-009-recurrence-execution-service`
- **Dependência:** `T-007`
- **ADR a Atualizar:** `ADR-002` e `ADR-004`
- **Definition of Done (DoD):**
  - [x] `app/services/recurrence_execution_service.rb` implementado com execução atômica via `ActiveRecord::Base.transaction`.
  - [x] Tratamento transparente de duplicidade (`ActiveRecord::RecordNotUnique`) garantindo idempotência estrita.
  - [x] `bundle exec rspec spec/services/recurrence_execution_service_spec.rb` passa com 0 falhas.
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Atualizar `ADR-002` e `ADR-004` em `docs/adrs/` com as referências ao serviço implementado.

#### [ ] `T-011`: Dashboard e Filtros Temporais com Turbo Frames (RF-007, RF-008)
- **Status:** 🔴 **Bloqueada**
- **Tech Spec:** [TS-T011-dashboard-temporal-filters-hotwire.md](./TS-T011-dashboard-temporal-filters-hotwire.md)
- **Branch:** `feat/T-011-dashboard-temporal-filters-hotwire`
- **Dependência:** `T-004, T-008`
- **ADR a Formalizar:** `docs/adrs/ADR-003-server-driven-reactive-ui-with-rails-8-and-hotwire.md`
- **Definition of Done (DoD):**
  - [ ] `DashboardController`, `PeriodFilterable` concern e views com Turbo Frames (`dashboard_metrics`, `transactions_list`).
  - [ ] Suporte a filtros `day`, `month`, `year` e `custom` (máximo de 365 dias).
  - [ ] `bundle exec rspec spec/requests/dashboard_spec.rb` passa com 0 falhas.
  - [ ] `bundle exec rubocop` sem ofensas.
  - [ ] Formalizar a `ADR-003` em `docs/adrs/`.

---

### Onda 6: Fatias Verticais Finais

#### [x] `T-010`: Implementação do RecurrenceProcessorService e Sidekiq Workers de Recorrência
- **Status:** 🟢 **Concluída (PR Aberto)**
- **Tech Spec:** [TS-T010-recurrence-processor-and-workers.md](./TS-T010-recurrence-processor-and-workers.md)
- **Branch:** `feat/T-010-recurrence-processor-and-workers`
- **Dependência:** `T-002, T-009`
- **ADR a Formalizar:** `docs/adrs/ADR-010-fan-out-cron-scheduling-for-recurring-transactions.md` (Formalizada)
- **Definition of Done (DoD):**
  - [x] `RecurrenceProcessorService`, `RecurrenceSchedulerWorker` e `RecurrenceWorker` implementados.
  - [x] Agendamento diário (`00:05 UTC`) configurado em `config/schedule.yml`.
  - [x] Suporte a cálculo retroativo (*catch-up*) e desativação automática ao atingir `end_date`.
  - [x] `bundle exec rspec spec/services/recurrence_processor_service_spec.rb spec/workers/` passa com 0 falhas.
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Formalizar a `ADR-010` em `docs/adrs/`.

#### [x] `T-012`: CRUD Reativo de Movimentações com Turbo Streams e Stimulus (RF-002, RF-003)
- **Status:** 🟢 **Concluída**
- **Tech Spec:** [TS-T012-reactive-transactions-crud-hotwire.md](./TS-T012-reactive-transactions-crud-hotwire.md)
- **Branch:** `feat/T-012-reactive-transactions-crud-hotwire`
- **Dependência:** `T-011`
- **ADR a Atualizar:** `ADR-003`
- **Definition of Done (DoD):**
  - [x] `TransactionsController` operando sobre `Current.user.transactions` com templates Turbo Stream reativos.
  - [x] Controller Stimulus para visibilidade/obrigatoriedade condicional de `payment_method` (entradas vs. saídas).
  - [x] Resposta indistinguível `404 Not Found` em acessos cruzados.
  - [x] `bundle exec rspec spec/requests/transactions_spec.rb` passa com 0 falhas.
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Atualizar `ADR-003` com os contratos de Turbo Stream e Stimulus implementados.

---

### Onda 7: Observabilidade & Governança

#### [x] `T-014`: Observabilidade, Telemetria e Product Analytics (PostHog & Lograge)
- **Status:** 🟢 **Concluída / Implementada**
- **Tech Spec:** [TS-T014-observabilidade-telemetria-posthog-lograge.md](./TS-T014-observabilidade-telemetria-posthog-lograge.md)
- **Branch:** `feat/T-014-observabilidade-telemetria-posthog-lograge`
- **Dependência:** `T-004, T-012, T-013`
- **ADR Formalizada:** `docs/adrs/ADR-012-observabilidade-telemetria-posthog-lograge.md`
- **Definition of Done (DoD):**
  - [x] Lograge configurado para logs estruturados em JSON contendo `request_id`, `user_id`, `duration` e `status`.
  - [x] `TelemetryService` implementado encapsulando PostHog com tratamento fail-open e chamadas não-bloqueantes.
  - [x] Eventos-chave instrumentados (`user_logged_in`, `transaction_created`, `recurrence_created`, `dashboard_filtered`).
  - [x] Isolamento em testes garantindo zero chamadas externas durante a execução do RSpec.
  - [x] `bundle exec rspec` passa com 0 falhas.
  - [x] `bundle exec rubocop` sem ofensas.
  - [x] Formalizar a `ADR-012` em `docs/adrs/`.

---

### Onda 8: Polimento de UI & Correções

#### [x] `T-015`: Correção de Layout dos Botões e Status nas Recorrências
- **Status:** 🟢 **Concluída / Testes Validados**
- **Tech Spec:** [TS-T015-correcao-layout-botoes-status-recorrencias.md](./TS-T015-correcao-layout-botoes-status-recorrencias.md)
- **Branch:** `fix/T-015-correcao-layout-botoes-status-recorrencias`
- **Dependência:** `T-013`
- **Origem:** Artia [#34027380](https://app.artia.com/a/6797073/f/6797078/activities/34027380)
- **Definition of Done (DoD):**
  - [x] Aplicar `sm:w-auto` no elemento `link_to` de edição em `_recurrence.html.erb`.
  - [x] Preservar simetria de 3 colunas (`grid-cols-3`) no layout mobile.
  - [x] Harmonizar alinhamento vertical e centragem da tag de status ("Ativa" / "Pausada") com o seletor de tipo.
  - [x] `bundle exec rspec spec/requests/recurrences_spec.rb` passando com 0 falhas.
  - [x] `bundle exec rubocop` sem ofensas.

#### [ ] `T-016`: Redesign UI/UX: Slide-over Drawer de Transações, Harmonização do Header e Padronização de Cards
- **Status:** 🟡 **Especificada (Aguardando Planejamento)**
- **Tech Spec:** [TS-T016-redesign-ui-ux-drawer-transacoes-e-padronizacao-visual.md](./TS-T016-redesign-ui-ux-drawer-transacoes-e-padronizacao-visual.md)
- **Branch:** `refactor/T-016-redesign-ui-ux-drawer-transacoes-e-padronizacao-visual`
- **Dependência:** `T-011, T-012, T-013`
- **Origem:** Artia [#34027427](https://app2.artia.com/a/6797073/f/6797078/activities/34027427)
- **Definition of Done (DoD):**
  - [ ] Implementar `drawer_controller.js` (Stimulus) para abertura, fechamento suave, backdrop e atalho Escape.
  - [ ] Converter o formulário de transação para Slide-over Drawer acionado por botão "+ Nova Transação" (desktop) e FAB flutuante (mobile).
  - [ ] Integrar abertura do Drawer para edição completa de transação via Turbo Frame.
  - [ ] Harmonizar alturas (`h-9`), paddings e alinhamento dos elementos utilitários do Header (Language, Theme, User Chip, Logout).
  - [ ] Reestruturar o layout do Dashboard para utilizar 100% da largura útil sem a coluna fixa de formulário.
  - [ ] Padronizar classes de bordas, cantos e paddings dos cards (Métricas, Gráficos, Extrato e Recorrências).
  - [ ] `bundle exec rspec` passando com 0 falhas e preservação de testes de regressão.
  - [ ] `bundle exec rubocop` sem ofensas.

---

## 5. Diretrizes Operacionais do Checklist

1. **Branch por Task:** Toda tarefa deve ser desenvolvida em branch específica nomeada segundo a coluna `Branch`.
2. **Docs-as-Code & ADRs:** Nenhuma task atinge DoD sem que a respectiva ADR seja promovida/atualizada em `docs/adrs/` e validada contra [potential-adrs-index.md](../../adrs/potential-adrs-index.md).
3. **Atualização Contínua:** Ao abrir um PR para uma nova task, marque a caixa correspondente neste checklist com `[x]` e anote o status `PR Aberto`. Ao concluir o merge, altere o status para `Concluída (Merged)`.
