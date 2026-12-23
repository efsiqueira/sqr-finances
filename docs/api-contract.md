# API & Hotwire Contract — SQR Finances (`PRD-002` / `TS-002`)

Este documento especifica as rotas, parâmetros, Turbo Frames, Turbo Streams, códigos de status HTTP, helpers e partials compartilhados expostos pelo Backend para consumo direto pelo **Frontend Engineer** (Rails 8 + Hotwire / Server-Driven UI).

- **Branch base:** `feat/ui-ux-modernization-prd-002` (criada a partir de `master`, sem mesclar PR #57 — `ADR-015`).
- **Task Artia:** `34307236` — *[Backend] Suporte Hotwire/Turbo Stream para Drawer de Recorrências, Navegação de Períodos e i18n*.
- **Isolamento Multi-Tenant (`ADR-008`):** todas as rotas autenticadas operam exclusivamente sobre `Current.user`. Tentativas de acessar recursos de outro usuário ou recorrências com soft-delete retornam **HTTP `404 Not Found`** sem vazar existência.
- **Variáveis de ambiente:** nenhuma nova variável de ambiente é exigida (`.env.example` inalterado).

---

## 1. Dashboard & Navegação Temporal (`US-03`)

### Rota
- `GET /` (`root_path`) e `GET /dashboard` (`dashboard_path`)

### Query Parameters Aceitos
| Parâmetro | Valores / Formato | Default | Comportamento |
|---|---|---|---|
| `period` | `day` | `month` | `year` | `custom` | `session[:dashboard_period]` ou `"month"` | Seleciona granularidade e persiste na sessão. Valores inválidos caem em `"month"`. |
| `date` | `YYYY-MM-DD` (ISO-8601) | `session[:dashboard_ref_date]` ou `Date.current` | Data âncora usada para calcular o intervalo (`day`/`month`/`year`) e exposta na view como `@ref_date`. |
| `start_date` | `YYYY-MM-DD` (ISO-8601) | `session[:dashboard_start_date]` ou início do mês de `@ref_date` | Usado quando `period=custom`. |
| `end_date` | `YYYY-MM-DD` (ISO-8601) | `session[:dashboard_end_date]` ou fim do mês de `@ref_date` | Usado quando `period=custom`. Se `end_date < start_date`, faz fallback para o mês atual com `@filter_error`. Se `(end_date - start_date) > 365`, clampa em `start_date + 365.days` com `@filter_error` (`RF-007`). |
| `query` | string livre | `nil` | Busca case-insensitive por título da transação. |
| `transaction_type` | `all` | `income` | `expense` | `"all"` | Filtro por tipo. |
| `payment_method` | `all` | `pix` | `debit` | `boleto` | `cash` | `"all"` | Filtro por forma de pagamento. |
| `sort` | `date_desc` | `date_asc` | `amount_desc` | `amount_asc` | `title_asc` | `title_desc` | `"date_desc"` | Ordenação do extrato. |
| `group_by` | `none` | `day` | `month` | `"none"` | Agrupamento do extrato com subtotais. |
| `page` | inteiro `>= 1` | `1` | Paginação (25 registros/página). |

### Variáveis de Instância e Helpers Disponíveis na View
- `@start_date`, `@end_date`, `@period`, `@ref_date`, `@filter_error`, `@metrics`, `@pagination`.
- `DashboardHelper` (`app/helpers/dashboard_helper.rb`):
  - `prev_period_date(@period, @ref_date)` → retorna `Date` determinístico (`day`: `-1.day`; `month`: `prev_month.beginning_of_month`; `year`: `prev_year.beginning_of_year`).
  - `next_period_date(@period, @ref_date)` → retorna `Date` determinístico (`day`: `+1.day`; `month`: `next_month.beginning_of_month`; `year`: `next_year.beginning_of_year`).
  - `period_display_label(@period, @ref_date, start_date: @start_date, end_date: @end_date)` → rótulo localizado em `pt-BR`/`en`.
  - `current_period?(@period, @ref_date)` → `Boolean` (para exibir/ocultar atalho `Hoje` / `Today`).
  - `active_secondary_filters_count(transaction_type: @transaction_type, payment_method: @payment_method, sort: @sort, group_by: @group_by)` → inteiro `0..4` para o badge do botão `Filtros (N)` no mobile.

### Contrato de `@metrics` (`FinancialAggregationService::Result` & `DashboardChartsService`)
- `opening_balance` (`BigDecimal`) — saldo acumulado anterior ao início do período (`occurred_at < @start_date`, 1 query SQL agregada — ADR-001).
- `total_income`, `total_expense`, `period_result`, `accumulated_balance` (`BigDecimal`) — métricas consolidadas (`accumulated_balance == opening_balance + period_result`; `period_result` preservado por compatibilidade).
- `income_count`, `expense_count` (`Integer`) — quantidade de lançamentos de entrada e saída no período selecionado (agregados na mesma query SQL de `period_aggregates`, 0 queries extras).
- `income_variation_pct`, `expense_variation_pct` (`Float | nil`, 1 casa decimal) — variação percentual de `total_income` e `total_expense` frente ao período imediatamente anterior de mesma duração em dias (agregados na mesma query SQL histórica de `opening_balance`, 0 queries extras sobre `transactions`). Protegido contra divisão por zero: retorna `nil` quando base anterior e atual forem `0`, `100.0` quando anterior for `0` e atual `> 0`, ou `(((atual - anterior) / anterior) * 100).round(1)`.
- `active_recurrences_count` (`Integer`) — total de regras de recorrência ativas e não deletadas (`not_deleted.where(active: true)`) pertencentes ao usuário autenticado (`ADR-008`), para exibir no subtítulo de `Visão Geral`.
- `balance_sparkline` (`Array<Float>`, frozen) — série acumulada por bucket (`:day` ou `:month`) derivada dos buckets de `cash_flow_chart` sem queries extras (em períodos de 1 dia retorna `[opening_balance, accumulated_balance]`).
- `balance_variation_pct` (`Float`, 1 casa decimal) — variação percentual do saldo no período (`(period_result / opening_balance.abs) * 100`, com fallback seguro sem divisão por zero quando `opening_balance == 0`: `0.0`, `100.0` ou `-100.0`).
- `commitment_percentage` (`Float`, 1 casa decimal) — `%` de comprometimento (`(total_expense / total_income) * 100`; retorna `100.0` quando `total_income == 0 && total_expense > 0`, `0.0` quando ambos são zero; pode superar `100.0` quando despesas excedem receitas — limitar largura visual da barra em `100%` na view).
- `payment_methods_chart` (`DashboardChartsService::PaymentMethodsData`) — expõe `labels`, `keys`, `amounts`, `percentages`, `colors` (paleta contrastante Penpot Fase 2: `pix` `#164EC4`, `debit` `#0D7A48`, `boleto` `#C93434`, `cash` `#B45309`), `color_tokens` (`--chart-donut-1`..`--chart-donut-4`, alinhado 1:1 com `keys` para override por tema Light/Dark no Stimulus), `total` e `has_data`. Valores positivos cujo arredondamento resulte em `0.0%` mantêm `amounts[i] > 0` e `percentages[i] == 0.0` para formatação `< 0,1%` na camada de apresentação.

### Turbo Frames no Dashboard
- `turbo-frame#dashboard_metrics` — cards de KPI (`data-testid`: `card-accumulated-balance`, `card-income`, `card-expense`).
- `turbo-frame#dashboard_charts` — gráficos (`data-testid`: `card-cash-flow-chart`, `card-payment-methods-chart`).
- `turbo-frame#transactions_list` — filtros, listagem (`#transactions_table_body`, `#transactions_count`, `#empty_transactions_row`) e paginação.

---

## 2. Transações — Drawer, Edição Inline & Turbo Streams (`US-05`)

### Rotas
| Método | Rota | Helper | Descrição |
|---|---|---|---|
| `GET` | `/transactions/new` | `new_transaction_path` | Renderiza formulário de criação dentro de `turbo-frame#transaction_form_container` (título `#transaction_drawer_title`). |
| `POST` | `/transactions` | `transactions_path` | Cria transação (`transaction[title, amount, transaction_type, payment_method, occurred_at]`). |
| `GET` | `/transactions/:id/edit` | `edit_transaction_path(tx)` | Carrega formulário de edição dentro de `turbo-frame#transaction_form_container` (`404` se outro tenant). |
| `PATCH` | `/transactions/:id` | `transaction_path(tx)` | Atualiza transação. Aceita query/body `inline=true` para edição inline na listagem. |
| `DELETE` | `/transactions/:id` | `transaction_path(tx)` | Exclui transação (`404` se outro tenant). |
| `DELETE` | `/transactions/bulk_destroy` | `bulk_destroy_transactions_path` | Exclui movimentações selecionadas em lote (`Transactions::BulkActionService.destroy`), isolado por `Current.user`. |
| `PATCH` | `/transactions/bulk_update` | `bulk_update_transactions_path` | Atualiza tipo e/ou forma de pagamento em lote (`Transactions::BulkActionService.update`), isolado por `Current.user`. |

### Respostas Turbo Stream (`Accept: text/vnd.turbo-stream.html`)

| Ação | Status | Ações Turbo Stream Emitidas |
|---|---|---|
| `POST /transactions` (sucesso) | `200 OK` | `remove #empty_transactions_row`, `prepend #transactions_table_body`, `replace #dashboard_metrics`, `replace #dashboard_charts`, `update #transaction_form_container` (form limpo), `update #transactions_count`, `prepend #flash_messages` (`shared/ui/flash_toast`). |
| `POST /transactions` (inválido) | `422 Unprocessable Content` | `update #transaction_form_container` com `transactions/_form`, erros e dados preenchidos preservados (`data-controller="scroll-to"` no alerta de erro). Drawer permanece aberto via `turbo:submit-end->drawer#handleSubmitEnd`. |
| `PATCH /transactions/:id` (Drawer, sucesso) | `200 OK` | `replace dom_id(@transaction)`, `replace #dashboard_metrics`, `replace #dashboard_charts`, `replace #transaction_form_container` (form limpo), `prepend #flash_messages` (`shared/ui/flash_toast`). |
| `PATCH /transactions/:id?inline=true` (sucesso) | `200 OK` | `replace dom_id(@transaction)`, `replace #dashboard_metrics`, `replace #dashboard_charts`. **Não** reseta `#transaction_form_container` e não dispara toast invasivo. |
| `PATCH /transactions/:id` (Drawer, inválido) | `422 Unprocessable Content` | `update #transaction_form_container` com erros e valores preservados. |
| `PATCH /transactions/:id?inline=true` (inválido) | `422 Unprocessable Content` | `replace dom_id(@transaction)` restaurando o estado persistido do registro. |
| `DELETE /transactions/:id` (sucesso) | `200 OK` | `remove dom_id(@transaction)`, se total restante `== 0` executa `update #transactions_table_body` com `transactions/_empty_state` (`#empty_transactions_row`), `replace #dashboard_metrics`, `replace #dashboard_charts`, `update #transactions_count`, `prepend #flash_messages` (`shared/ui/flash_toast`). |

> **Atenção para o Frontend Engineer (`transactions/_empty_state.html.erb`):** ao migrar `_list.html.erb` para Single-DOM Responsive Grid (`ADR-014` — Onda 3), atualize apenas `app/views/transactions/_empty_state.html.erb` de `<tr id="empty_transactions_row"><td colspan="6">...` para `<div id="empty_transactions_row">...`; tanto `_list.html.erb` quanto `destroy.turbo_stream.erb` já consomem esse único partial.

### Ações em Lote — Floating Bulk Action Dock (`PR 3` · Penpot)

#### `DELETE /transactions/bulk_destroy` (`bulk_destroy_transactions_path`)
- **Autenticação / Isolamento (`ADR-008`):** exige usuário autenticado (`302` → `/login` se deslogado). Opera estritamente sobre `Current.user.transactions.where(id: sanitized_ids)` dentro de `ActiveRecord::Base.transaction`, anulando vínculos em `recurrence_executions` antes da remoção. IDs de outros tenants são ignorados silenciosamente; se nenhum registro válido pertencer a `Current.user`, retorna `422` sem vazar existência.
- **Entrada:**
  - `transaction_ids[]`: array de IDs positivos (sanitizados e deduplicados no servidor).
  - Parâmetros de contexto opcionais para preservar o estado atual do extrato: `period`, `date`, `start_date`, `end_date`, `query`, `transaction_type`, `payment_method`, `sort`, `group_by`, `page`.
- **Sucesso (`200 OK` Turbo Stream / `303 See Other` HTML):**
  - Turbo Stream:
    - `update #transactions_list` com `transactions/_list` (preserva o `<turbo-frame id="transactions_list">`, recalcula paginação com clamp automático para última página válida, mantém links de paginação apontando para `GET /dashboard?...` via `pagination_query_params` (`base_route: :dashboard`) e reseta o estado visual do Bulk Dock).
    - `replace #dashboard_metrics` com `dashboard/_metrics`.
    - `replace #dashboard_charts` com `dashboard/_charts`.
    - `prepend #flash_messages` com `shared/ui/flash_toast` (`type: :notice`, chave `flash.transactions.bulk_destroyed` com pluralização `one`/`other`).
  - HTML: redireciona `303 See Other` para `dashboard_path(context_params)` com `flash[:notice]`.
  - Telemetria: `TelemetryService.capture("transactions_bulk_deleted", { count: affected_count })`.
- **Erros (`422 Unprocessable Content`):**
  - `empty_selection` (`transaction_ids` vazio/inválido) ou `not_found_or_empty` (nenhum ID válido do usuário).
  - Turbo Stream: `prepend #flash_messages` com `shared/ui/flash_toast` (`type: :alert`, chaves `flash.transactions.bulk_errors.*`).
  - HTML: renderiza `dashboard/index` com `flash.now[:alert]` e status `422`.

#### `PATCH /transactions/bulk_update` (`bulk_update_transactions_path`)
- **Autenticação / Isolamento (`ADR-008`):** mesmas garantias de `bulk_destroy` (escopo estrito em `Current.user` + transação ACID).
- **Entrada (sem colisão com filtros do extrato):**
  - `transaction_ids[]`: array de IDs positivos.
  - Payload de alteração (preferencialmente aninhado sob `bulk[...]` para não colidir com os filtros `transaction_type` e `payment_method` do extrato):
    - `bulk[transaction_type]`: `"income"` | `"expense"` (ou alias plano `bulk_transaction_type`).
    - `bulk[payment_method]`: `"pix"` | `"debit"` | `"boleto"` | `"cash"` (ou alias plano `bulk_payment_method`).
  - Parâmetros de contexto opcionais do extrato: `period`, `date`, `start_date`, `end_date`, `query`, `transaction_type`, `payment_method`, `sort`, `group_by`, `page`.
- **Regras de Domínio (`Transactions::BulkActionService`):**
  - Alterar para `bulk[transaction_type] = "income"` limpa `payment_method = nil` em todos os registros selecionados.
  - Alterar para `bulk[transaction_type] = "expense"` exige `bulk[payment_method]` válido (`pix` | `debit` | `boleto` | `cash`); caso contrário retorna `422` (`payment_method_required`).
  - Enviar apenas `bulk[payment_method]` atualiza somente as movimentações selecionadas com `transaction_type == "expense"` (preservando `income` intactas) e retorna `metadata[:skipped_income_count]` com a quantidade de receitas ignoradas na seleção do próprio usuário (`0` quando não houver receitas ignoradas; nunca contabiliza IDs de outros tenants); se nenhuma selecionada for `expense`, retorna `422` (`no_eligible_expenses`).
  - Atributos fora da whitelist (`transaction_type`, `payment_method`), valores inválidos ou `bulk` malformado retornam `422` (`invalid_attributes`).
- **Sucesso (`200 OK` Turbo Stream / `303 See Other` HTML):**
  - Mesmas 4 ações Turbo Stream de `bulk_destroy` (`update #transactions_list`, `replace #dashboard_metrics`, `replace #dashboard_charts`, `prepend #flash_messages` com `flash.transactions.bulk_updated`).
  - **Feedback `RF-003` em seleção mista (`PR 4` · Fase 2):** quando `metadata[:skipped_income_count] > 0`, `@bulk_notice` (tanto no toast Turbo Stream quanto no `flash[:notice]` HTML) combina `flash.transactions.bulk_updated` com `flash.transactions.bulk_updated_skipped_incomes` (PT-BR/EN com pluralização `one`/`other`), informando explicitamente que a forma de pagamento aplica-se apenas às saídas.
  - Telemetria: `TelemetryService.capture("transactions_bulk_updated", { count: affected_count, updated_fields: [...] })`.
- **Nota para o Frontend Engineer (Bulk Dock):** envie os campos de contexto do extrato atual como `hidden_field` nos formulários do `_bulk_dock.html.erb`, envie a mutação em `bulk[transaction_type]` / `bulk[payment_method]` e mantenha o repasse `base_route: (local_assigns.key?(:pagination_query_params) ? :dashboard : nil), query_params: local_assigns[:pagination_query_params]` ao renderizar `shared/pagination` em `transactions/_list.html.erb`.

---

## 3. Recorrências — Drawer, Toggle, Edição Inline & Turbo Streams (`US-06`)

### Rotas
| Método | Rota | Helper | Descrição |
|---|---|---|---|
| `GET` | `/recurrences` | `recurrences_path` | Listagem paginada (`@recurrences`, `@pagination`) e resumo consolidado (`@summary` via `RecurrenceSummaryService`) de recorrências ativas/pausadas (`not_deleted`). |
| `GET` | `/recurrences/new` | `new_recurrence_path` | Renderiza formulário dentro de `turbo-frame#recurrence_form_container` (título `#recurrence_drawer_title`). |
| `POST` | `/recurrences` | `recurrences_path` | Cria regra (`recurrence[title, amount, transaction_type, payment_method, frequency, start_date, end_date, active]`). |
| `GET` | `/recurrences/:id/edit` | `edit_recurrence_path(rec)` | Carrega formulário de edição dentro de `turbo-frame#recurrence_form_container` (`404` se outro tenant ou soft-deleted). |
| `PATCH` | `/recurrences/:id` | `recurrence_path(rec)` | Atualiza regra. Aceita `inline=true` para edição inline. |
| `PATCH` | `/recurrences/:id/toggle_active` | `toggle_active_recurrence_path(rec)` | Alterna `active` sem resetar `#recurrence_form_container`. |
| `DELETE` | `/recurrences/:id` | `recurrence_path(rec)` | Executa `soft_delete!` preservando transações passadas (`RF-006`). |

### Respostas Turbo Stream (`Accept: text/vnd.turbo-stream.html`)

| Ação | Status | Ações Turbo Stream Emitidas |
|---|---|---|
| `POST /recurrences` (sucesso) | `200 OK` | `prepend #recurrences_list`, `update #recurrence_form_container` (form limpo), `remove #empty_state`, `replace #recurrences_summary` (`recurrences/_summary`), `update #sidebar_active_recurrences_count`, `prepend #flash_messages` (`shared/ui/flash_toast`). |
| `POST /recurrences` (inválido) | `422 Unprocessable Content` | `update #recurrence_form_container` com `recurrences/_form`, erros e dados preenchidos preservados (`data-controller="scroll-to"`). |
| `PATCH /recurrences/:id` (Drawer, sucesso) | `200 OK` | `replace dom_id(@recurrence)`, `replace #recurrences_summary`, `update #sidebar_active_recurrences_count`, `update #recurrence_form_container` (form limpo), `prepend #flash_messages` (`shared/ui/flash_toast`). |
| `PATCH /recurrences/:id?inline=true` (sucesso) | `200 OK` | `replace dom_id(@recurrence)`, `replace #recurrences_summary`, `update #sidebar_active_recurrences_count`. **Não** reseta `#recurrence_form_container`. |
| `PATCH /recurrences/:id` (Drawer, inválido) | `422 Unprocessable Content` | `update #recurrence_form_container` com erros e dados preservados. |
| `PATCH /recurrences/:id?inline=true` (inválido) | `422 Unprocessable Content` | `replace dom_id(@recurrence)` restaurando dados persistidos. |
| `PATCH /recurrences/:id/toggle_active` | `200 OK` | `replace dom_id(@recurrence)`, `replace #recurrences_summary`, `update #sidebar_active_recurrences_count`, `prepend #flash_messages` (`shared/ui/flash_toast`). **Preserva** `#recurrence_form_container`. |
| `DELETE /recurrences/:id` (sucesso) | `200 OK` | `remove dom_id(@recurrence)`, se contagem restante `== 0` executa `update #recurrences_list` com `recurrences/_empty_state` (`#empty_state`), `replace #recurrences_summary`, `update #sidebar_active_recurrences_count`, `prepend #flash_messages` (`shared/ui/flash_toast`). |

### Contrato de `@summary` (`RecurrenceSummaryService::Result`)
- Calculado em **1 query SQL agrupada** sobre `Current.user.recurrences.not_deleted` (`ADR-008` / `ADR-011`, zero N+1) e exposto em `index`, `create`, `update`, `toggle_active` e `destroy`.
- `total_count` (`Integer`) — total de regras não deletadas (ativas + pausadas).
- `active_count` (`Integer`) — total de regras não deletadas com `active: true` (usado também para atualizar `#sidebar_active_recurrences_count`; no-op seguro se o elemento não existir no DOM).
- `monthly_income`, `monthly_expense` (`BigDecimal`, 2 casas decimais) — soma das regras ativas normalizada para base mensal (`monthly`: `amount`, `weekly`: `amount * 52 / 12`, `yearly`: `amount / 12`).
- `has_non_monthly` (`Boolean`) — `true` quando existe ao menos uma regra ativa `weekly` ou `yearly` (para exibir nota discreta `"mensal estimado"` na UI).
- Partial de contrato: `app/views/recurrences/_summary.html.erb` (`locals: (summary:)`, wrapper `#recurrences_summary`).

---

## 4. Perfil (`turbo-frame#modal`) & Header Parity

### Rotas
- `GET /profile/edit` (`edit_profile_path`) → renderiza modal em `turbo-frame#modal`.
- `PATCH /profile` (`profile_path`) → parâmetros `user[name, username, email, password, password_confirmation]`.

### Respostas Turbo Stream
- **Sucesso (`200 OK`):**
  - `update #modal` (`""`)
  - `update #header_user_avatar` (`@user.initials`)
  - `update #header_user_info` usando `shared/_header_user_info` (mantém nome + `plan_badge(@user.plan, size: :xs)` + `@username` em paridade com o layout)
  - `prepend #flash_messages` (`shared/ui/flash_toast`)
- **Inválido (`422 Unprocessable Content`):**
  - `replace #profile_form` com `profiles/_form` preservando campos e exibindo erros.

---

## 5. Painel Admin (`/admin`)

- Protegido por `AdminConstraint` + `Admin::BaseController#require_admin!` (`404 Not Found` para não-admins/deslogados).
- `GET /admin/users` (`admin_users_path`):
  - Query params: `q` (busca por nome/username/email), `role` (`admin` | `regular`), `plan` (chave do plano: `free` | `pro` | `enterprise`), `page`. Filtros compõem entre si sem perder parâmetros ativos.
  - Otimizado contra N+1 com `User.includes(:plan)` + contagens agrupadas `@transactions_counts` e `@recurrences_counts`.
  - Exibe `plan_badge(user.plan)` e badge `Personalizado` / `Customized` quando `user.custom_features_override?`.
  - Tabela vazia com `colspan="7"` e 100% internacionalizada (`pt-BR`/`en`).
- `GET /admin/users/:id` (`admin_user_path(user)`):
  - Carrega `@available_plans` (`Plan.ordered`), `@plan_change_logs` (`includes(:from_plan, :to_plan, :changed_by).recent_first`, zero N+1), `@transactions_count`, `@recurrences_count` e `@active_recurrences_count`.
  - Renderiza card **"Plano e recursos"** (`_plan_management.html.erb`) com prévia de impacto dinâmica (`plan_override_controller.js`), disclosure para personalização individual e card **"Histórico de alterações de plano"** (`_plan_history.html.erb`, imutável).
- `PATCH /admin/users/:id`:
  - Parâmetros permitidos: `reset_features` (raiz) e `user[plan_id, reason, expected_from_plan_id, custom_features_enabled, features[], custom_features{}]`.
  - **Troca de plano (`plan_id != @user.plan.id`):** delega exclusivamente para `Billing::ChangePlanService` (`source: "admin"`, `actor: Current.user`, `reason` obrigatório até 500 chars, `expected_from_plan_id` para detecção de conflito concorrente). Atualiza `subscriptions.plan_id`, `users.plan_id`, limpa `users.custom_features = {}` atomicamente e cria `PlanChangeLog` imutável. Permite que o admin altere o próprio plano (`source: "admin"`).
  - **Erro (`422 Unprocessable Content`):** quando `reason` está ausente/excede 500 chars, plano inválido ou conflito concorrente (`expected_from_plan_id`), re-renderiza `:show` preservando `@selected_plan_id`, `@reason` e `@selected_plan_diff`, exibindo alerta no topo e erro inline (`role="alert"`) sem mutar o banco.
  - **Mesmo plano / `reset_features`:** mantém personalização/reset de `custom_features` sem exigir `reason`, validando `expected_from_plan_id` sob lock para retornar `422` em caso de alteração concorrente de plano sem sobrescrever `custom_features`.
- `PATCH /admin/users/:id/toggle_admin`:
  - Alterna privilégio admin (bloqueando auto-revogação) com mensagens flash localizadas em PT-BR/EN.
- **Reconciliação (`PEND-01`):** migration idempotente `ReconcileDivergentUserSubscriptions` + salvaguarda em `Billing::ChangePlanService` (dentro de `user.with_lock`) reconciliam assinaturas ativas ausentes ou divergentes de `users.plan_id`, gravando `PlanChangeLog` `source: "system"` com `metadata: { reconciled: true, reference: "PEND-01" }`.

---

## 6. Partials Compartilhados, Helpers & Contrato de Toast / Drawer

| Artefato | Caminho | Contrato |
|---|---|---|
| **Flash Toast** | `app/views/shared/ui/_flash_toast.html.erb` | Strict locals: `(type: :notice, message:)`. Suporta `:notice`, `:alert`, `:warning`, `role="alert"`, `data-controller="auto-dismiss"` e `pointer-events-auto`. Injetado via `turbo_stream.prepend "flash_messages"` no container `<div id="flash_messages" aria-live="polite">`. |
| **Empty State** | `app/views/shared/ui/_empty_state.html.erb` | Strict locals: `(title:, description: nil, icon: :document, action_label: nil, action_path: nil, action_data: {})`. Ícones: `:document`, `:recurrence`, `:search`. |
| **Header User Info** | `app/views/shared/_header_user_info.html.erb` | Strict locals: `(user:)`. Fonte única de verdade para `#header_user_info` no layout e em `profiles/update.turbo_stream.erb`. |
| **Drawer Submit Hook** | `transactions/_form.html.erb` e `recurrences/_form.html.erb` | Ambos os `form_with` declaram `action: "turbo:submit-end->drawer#handleSubmitEnd"`, com títulos `#transaction_drawer_title` e `#recurrence_drawer_title` para `aria-labelledby`. |
| **Helpers** | `app/helpers/dashboard_helper.rb`, `app/helpers/ui_helper.rb`, `app/helpers/application_helper.rb` | `DashboardHelper` (navegação temporal e contagem de filtros secundários), `UiHelper` (`ui_card_classes`, `ui_button_classes`, `ui_input_classes`), `ApplicationHelper#plan_badge` (piso mínimo `text-xs` / `12px`). |
| **Sidebar Recurrences Badge Helper** | `app/controllers/application_controller.rb` | `helper_method :active_recurrences_count` memoizado por request (`Current.user.recurrences.not_deleted.where(active: true).count`, retorna `0` sem usuário autenticado). Disponível em todas as rotas autenticadas (`/`, `/recurrences`, `/admin/*`) para alimentar `#sidebar_active_recurrences_count` (atualizável via Turbo Stream em Recorrências). |
| **Locales** | `config/locales/pt-BR.yml`, `config/locales/en.yml` | 100% de paridade PT-BR/EN para períodos (`dashboard.periods.*`), ações (`dashboard.actions.*`), menu de conta (`layout.account_menu.*`), filtros mobile (`transactions.filter.toggle_button`, `active_count`), recorrências (`recurrences.index.*`), estados vazios (`empty_cta`) e admin (`admin.users.*`). |

---

## 7. Planos & Troca de Plano Self-Service (`/plans`, `/subscription`)

### Rotas (sempre autenticadas; escopo exclusivo em `Current.user`)
- `GET /plans` (`plans_path`) → página completa com `#current_plan_card`, `#plans_grid`, `#plans_comparison`, `#plans_history` e `shared/ui/drawer` (`#plan_change_drawer` / `turbo-frame#plan_change_drawer_frame`).
- `GET /plans/:key/review` (`review_plan_path(key)`) → retorna `turbo-frame#plan_change_drawer_frame` com delta (`Billing::PlanDiff`), aviso **"Sem cobrança agora"**, alertas condicionais de `custom_features` e preservação de dados em downgrade, além de `expected_from_plan_id`. Retorna `404` se `:key` não existir ou não estiver ativo.
- `PATCH /subscription` (`subscription_path`) → parâmetros `target_plan_key` e `expected_from_plan_id` (nunca aceita `user_id`).

### Respostas Turbo Stream (`PATCH /subscription`)
- **Sucesso (`:ok`, `200 OK`) e Mesmo plano (`:noop`, `200 OK`):**
  - `replace #current_plan_card`, `replace #plans_grid`, `replace #plans_comparison`, `replace #plans_history`
  - `update #header_user_info`, `update_all [data-profile-info]`, `update_all [data-account-menu-plan-badge]`
  - `prepend #flash_messages` (`shared/ui/flash_toast` — `:notice` em `:ok`, `:warning` em `:noop`)
  - O Drawer fecha automaticamente via `drawer#handleSubmitEnd`.
- **Conflito concorrente (`:conflict`, `422 Unprocessable Content`):**
  - `update #plan_change_drawer_frame` com `plans/_review_drawer` recarregado (novo `expected_from_plan_id` + alerta inline `role="alert"`).
  - O Drawer permanece aberto (`event.detail.success === false`).
- **Inválido (`:invalid`, `422 Unprocessable Content`):**
  - `prepend #flash_messages` com `shared/ui/flash_toast` `:alert`.

