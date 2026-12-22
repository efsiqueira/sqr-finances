# Relatório de Code Review — Modernização UI/UX (`PRD-002` / `TS-002`)

- **Veredito Final:** **APROVADO COM SUGESTÕES NÃO-BLOQUEANTES** *(apto para merge após correção validada de `BLOQ-01` e do bug visual de `SUG-01` no commit `7ab55d2`)*
- **Data:** 2026-12-22 *(Re-auditoria final pós-correção)*
- **Auditor:** Code Reviewer (Staff Engineer)
- **Repositório / Branch:** `sqr-finances` · `feat/ui-ux-modernization-prd-002` contra `master`
- **Commits Auditados:** `aeb0d51`, `08d2744`, `b6245c6`, `e6acad9`, `7ff494e`, `a21022e`, `601de1a`, `7ab55d2`
- **Referência no Artia:** Épico `6859370` (`[Épico] Modernização UI/UX — SQR Finances (Desktop & Mobile)` · Tasks `34307232`–`34307238`)
- **Base de Referência:** `PRD-002`, `TS-002`, `docs/ui-spec.md`, `docs/api-contract.md`, `docs/qa-report.md`

---

## 1. Resumo Executivo

A re-auditoria do commit `7ab55d2` (`3 files changed, +7 / -2`) confirma a resolução limpa do único bloqueio anterior (**`BLOQ-01`**) e do defeito visual de entidade HTML literal em `/admin/users/:id` (**`SUG-01`**), sem introdução de regressões.

A entrega completa está aderente ao `TS-002` (`ADR-013`, `ADR-014`, `ADR-015`), segura sob isolamento multi-tenant (`ADR-008`), livre de vazamentos de listeners em Stimulus e validada localmente pela auditoria com **`bundle exec rspec`: 473 examples, 0 failures** e **`bundle exec rubocop`: 100 files inspected, no offenses detected**. **Branch liberada para merge.**

---

## 2. Resultado por Critério de Auditoria

| Critério | Status | Síntese |
|---|---|---|
| **1. Escopo & Higiene Git** | **Aprovado** *(com alerta de working tree)* | Zero migrations, zero novas gems, zero bundlers externos e PR #57 corretamente não mesclada (`ADR-015`). Manter o arquivo não rastreado `public/prototype.html` (126 KB) fora do Git antes de qualquer merge/deploy. |
| **2. Segurança & Multi-Tenancy (`ADR-008`)** | **Aprovado** | Isolamento `Current.user` + HTTP `404` preservado em `TransactionsController`, `RecurrencesController` e `Admin::BaseController`. Strong parameters estritos; CSRF ativo em todas as mutações; zero XSS nos usos de `html_safe` e substituição segura de `&larr;` por `←` Unicode sem `.html_safe`. |
| **3. Performance & Lifecycle Stimulus** | **Aprovado** | Eliminação de 3N queries em `Admin::UsersController#index` (`includes(:plan)` + contagens agrupadas). Turbo Streams enxutos preservando `<turbo-frame>` após fix de `BUG-01` (`7ff494e`). Todos os listeners, timers e `MutationObserver` limpos em `disconnect()`. CSS Tailwind v4 modularizado. |
| **4. Aderência Arquitetural & Funcional (`PRD-002` / `TS-002`)** | **Aprovado** | Partials strict-locals, `UiHelper`, `DashboardHelper`, Single-DOM Responsive Grid (`ADR-014`), Smart Flip em `inline_badge_controller.js` e navegação multi-mês do Flatpickr no popover `Personalizado` (`US-03`) corrigida no commit `7ab55d2`. |

---

## 3. Verificação da Re-auditoria (Commit `7ab55d2`)

### BLOQ-01 — Resolvido (`app/javascript/controllers/dropdown_controller.js`)
- **Correção verificada:** `handleOutsideClick(event)` agora inclui `if (event.target.closest(".flatpickr-calendar")) return`, impedindo que cliques nos controles de navegação de mês/ano do Flatpickr montados em `document.body` fechem o popover `Personalizado` (`US-03`).
- **Ausência de regressões:** Cliques fora do popover e do calendário continuam fechando ambos (Flatpickr fecha no `mousedown` via `documentClick`, e o popover fecha no `click`), e alternância entre dropdowns (`dropdown:open`) continua funcionando normalmente.
- **Status:** **ENCERRADO / APROVADO** *(ver nota técnica menor não-bloqueante em `SUG-05`)*.

### SUG-01 (Bug visual em `/admin/users/:id`) — Resolvido (`config/locales/pt-BR.yml`, `config/locales/en.yml`)
- **Correção verificada:** `admin.users.back_to_users` foi atualizado de `"&larr; ..."` para `"← Voltar para Usuários"` (`pt-BR.yml`) e `"← Back to Users"` (`en.yml`), corrigindo a renderização literal de `&larr;` em `app/views/admin/users/show.html.erb:5` sem necessidade de `.html_safe`.
- **Status:** **ENCERRADO** *(limpeza opcional de `.html_safe` redundantes em outras views mantida como backlog em `SUG-01`)*.

---

## 4. Sugestões Não-Bloqueantes (Melhorias Opcionais / Backlog)

### SUG-01 — Limpeza opcional de `.html_safe` redundantes em chaves i18n (Frontend / i18n)
- **Arquivos:** `app/views/transactions/new.html.erb:8`, `config/locales/pt-BR.yml:289`, `config/locales/en.yml:239`, `app/views/shared/_pagination.html.erb`, `app/views/admin/dashboard/index.html.erb:86`.
- **Detalhe:** O bug visual de `admin.users.back_to_users` já foi corrigido em `7ab55d2`. Como refinamento futuro, substituir `&larr;` por `←` também em `transactions.new.back_to_dashboard` permite remover o `.html_safe` em `transactions/new.html.erb:8`; nas chaves `*_html` (`previous_html`, `next_html`, `showing_html`, `view_all_html`), o `.html_safe` explícito é redundante porque `t()` já retorna `ActiveSupport::SafeBuffer`.

### SUG-02 — Nome e `@username` no corpo do Menu de Conta ficam desatualizados após `PATCH /profile` via Turbo Stream (Frontend)
- **Arquivos:** `app/views/shared/_header_account_menu.html.erb:23-27`, `app/views/profiles/update.turbo_stream.erb`.
- **Detalhe:** `profiles/update.turbo_stream.erb` atualiza `#header_user_avatar` e `#header_user_info` (resolvendo a paridade do `plan_badge`), mas o cabeçalho interno do popover (`Conectado como` → nome e `@username`) não possui alvo de Turbo Stream e só reflete a alteração após reload completo.

### SUG-03 — Convergência final de componentes residuais para tokens semânticos e Smart Flip em `custom_select` (Frontend)
- **Arquivos:** `app/views/shared/_custom_select.html.erb`, `app/javascript/controllers/custom_select_controller.js`, `app/views/shared/ui/_flash_toast.html.erb`, `app/views/shared/ui/_empty_state.html.erb`, `app/views/transactions/new.html.erb`, `app/helpers/application_helper.rb#plan_badge`.
- **Detalhe:** Consistente com `OBS-01` e `OBS-02` do QA, esses arquivos ainda misturam classes Tailwind legadas (`slate-*`, `blue-*`, `emerald-*`, `rose-*`, `amber-*`) em vez dos tokens semânticos de `tokens.css`, e `custom_select_controller.js` (campo `Frequência` no Drawer de Recorrências) ainda não aplica Smart Flip vertical.

### SUG-04 — Refinos pontuais de acessibilidade (ARIA e i18n) (Frontend)
- **Arquivos:**
  - `app/views/recurrences/_recurrence.html.erb:100,136`: adicionar `aria-haspopup="true"` e `aria-expanded="false"` nos botões inline de Frequência e Pagamento (paridade com Tipo e `transactions/_row.html.erb`).
  - `app/views/layouts/application.html.erb:55`, `app/views/shared/_bottom_nav.html.erb:1`, `app/views/admin/shared/_subnav.html.erb:21`: internacionalizar os `aria-label` fixos em inglês (`"Main navigation"`, `"Mobile navigation"`, `"Admin navigation"`).
  - `app/views/dashboard/index.html.erb:17-40`: o container `role="tablist"` envolve diretamente um `<div data-controller="dropdown">` (para rigor WAI-ARIA, filhos diretos de `tablist` devem ser `role="tab"`, ou usar `role="group"` no segmented control).

### SUG-05 — Micro-otimizações e refinamentos em Stimulus (`dropdown_controller.js`, `chart_controller.js`, `drawer_controller.js`) (Frontend)
- **Arquivos:**
  - `app/javascript/controllers/dropdown_controller.js:42-44,68`: no Flatpickr (`vendor/javascript/flatpickr.js`), a referência `_flatpickr` é anexada ao `<input>` (`.flatpickr-input`) e não ao container `.flatpickr-calendar` (logo `cal._flatpickr?.close()` é um no-op seguro; interações de mouse já fecham o calendário via `mousedown` do próprio Flatpickr). Caso se queira suportar fechamento programático e `Escape` fechando o calendário com foco no input (`allowInput: true`), iterar `this.element.querySelectorAll(".flatpickr-input")` e chamar `el._flatpickr?.close()` resolve ambos os casos.
  - `app/javascript/controllers/chart_controller.js:96-116`: chamar `getComputedStyle(document.documentElement)` uma única vez em `getThemePalette()` em vez de 10 vezes via `readToken()`.
  - `app/javascript/controllers/drawer_controller.js:55,68`: guardar o retorno de `requestAnimationFrame` em `this.openFrameId` e cancelá-lo em `close()`/`disconnect()` com `cancelAnimationFrame` para blindar contra `open()` seguido de `close()` dentro do mesmo frame (`< 16ms`).

### SUG-06 — Sincronização de `docs/api-contract.md`, micro-otimização em `Admin::UsersController` e higiene do working tree (Backend / Repo)
- **Arquivos / Itens:**
  - `docs/api-contract.md` (linhas 59, 89, 91): atualizar a documentação de `replace #transaction_form_container` / `replace #recurrence_form_container` para `update`, refletindo o fix de `BUG-01` (`7ff494e`).
  - `app/controllers/admin/users_controller.rb:23-24`: curto-circuitar `@transactions_counts = user_ids.any? ? ... : {}` (e idem para `@recurrences_counts`) evitando duas queries `WHERE user_id IN (NULL)` quando a busca retornar vazia.
  - **Higiene do Working Tree:** remover ou manter fora do Git o arquivo não rastreado `public/prototype.html` (126 KB) para evitar exposição pública acidental em `/prototype.html`. Avaliar também o versionamento dos documentos de spec atualmente não rastreados em `docs/`.
  - **Specs legados:** migrar os 6 `have_http_status(:unprocessable_entity)` remanescentes na suíte antiga para `:unprocessable_content` para zerar os warnings de depreciação do Rack.

---

## 5. Checklist de Segurança & Integridade Verificado

- [x] **Multi-tenancy (`ADR-008`):** `TransactionsController#set_transaction` (`Current.user.transactions.find`) e `RecurrencesController#set_recurrence` (`Current.user.recurrences.not_deleted.find`) garantem HTTP `404`.
- [x] **Autorização Admin:** `Admin::BaseController#require_admin!` lança `ActionController::RoutingError` (`404`); `toggle_admin` bloqueia auto-revogação.
- [x] **Strong Parameters:** `transaction_params`, `recurrence_params`, `user_params` (Profile e Admin) permitem estritamente campos autorizados.
- [x] **XSS & CSRF:** Zero uso inseguro de `html_safe`/`raw`/`innerHTML`; `csrf_meta_tags`, `csp_meta_tag` e tokens de autenticidade preservados em todos os `form_with` e `button_to`. (Nota futura: se CSP estrito sem `unsafe-inline` for ativado, adicionar `nonce: true` ao `<script>` anti-FOUC em `layouts/application.html.erb`).
- [x] **Zero alteração de banco / regras contábeis:** Nenhuma migration, nenhum cálculo financeiro migrado ao cliente, `MAX_CUSTOM_DAYS = 365` preservado em `PeriodFilterable`.
- [x] **Evidências automatizadas reexecutadas na re-auditoria (`7ab55d2`):** `bundle exec rspec` (`473 examples, 0 failures`) e `bundle exec rubocop` (`100 files inspected, no offenses detected`).
