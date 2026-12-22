# Relatório de Code Review — Modernização UI/UX (`PRD-002` / `TS-002`)

- **Veredito Final:** **REPROVADO COM BLOQUEIOS** *(1 bloqueio cirúrgico de Frontend + 6 sugestões não-bloqueantes)*
- **Data:** 2026-12-22
- **Auditor:** Code Reviewer (Staff Engineer)
- **Repositório / Branch:** `sqr-finances` · `feat/ui-ux-modernization-prd-002` contra `master`
- **Commits Auditados:** `aeb0d51`, `08d2744`, `b6245c6`, `e6acad9`, `7ff494e`, `a21022e` (72 arquivos alterados, `+3513 / -2139`)
- **Referência no Artia:** Épico `6859370` (`[Épico] Modernização UI/UX — SQR Finances (Desktop & Mobile)` · Tasks `34307232`–`34307238`)
- **Base de Referência:** `PRD-002`, `TS-002`, `docs/ui-spec.md`, `docs/api-contract.md`, `docs/qa-report.md`

---

## 1. Resumo Executivo

A implementação está bem estruturada, aderente ao `TS-002` (`ADR-013`, `ADR-014`, `ADR-015`), segura sob isolamento multi-tenant (`ADR-008`), livre de vazamentos de listeners em Stimulus e com qualidade técnica sólida (verificado localmente: **`bundle exec rspec`: 473 examples, 0 failures**; **`bundle exec rubocop`: 100 files inspected, no offenses detected**).

Entretanto, a auditoria identificou **1 defeito funcional bloqueante no Frontend (`BLOQ-01`)** que impede o uso normal do datepicker Flatpickr dentro do popover **Personalizado** da toolbar temporal (`US-03`): clicar para mudar de mês ou ano no calendário fecha imediatamente o popover. A correção é pontual (~6 linhas em `dropdown_controller.js`) e não requer mudanças de backend.

---

## 2. Resultado por Critério de Auditoria

| Critério | Status | Síntese |
|---|---|---|
| **1. Escopo & Higiene Git** | **Atenção** | Zero migrations, zero novas gems, zero bundlers externos e PR #57 corretamente não mesclada (`ADR-015`). Há um arquivo não rastreado `public/prototype.html` (126 KB) no working tree que **não** deve ser commitado nem publicado. |
| **2. Segurança & Multi-Tenancy (`ADR-008`)** | **Aprovado** | Isolamento `Current.user` + HTTP `404` preservado em `TransactionsController`, `RecurrencesController` e `Admin::BaseController`. Strong parameters estritos; CSRF ativo em todas as mutações; nenhum XSS nos usos de `html_safe` nem manipulação insegura de DOM em JS. |
| **3. Performance & Lifecycle Stimulus** | **Aprovado** | Eliminação de 3N queries em `Admin::UsersController#index` (`includes(:plan)` + contagens agrupadas). Turbo Streams enxutos preservando `<turbo-frame>` após fix de `BUG-01` (`7ff494e`). Todos os listeners, timers e `MutationObserver` limpos em `disconnect()`. CSS Tailwind v4 modularizado. |
| **4. Aderência Arquitetural & Funcional (`PRD-002` / `TS-002`)** | **Bloqueado (`BLOQ-01`)** | Partials strict-locals, `UiHelper`, `DashboardHelper`, Single-DOM Responsive Grid (`ADR-014`) e Smart Flip em `inline_badge_controller.js` muito bem executados, porém `dropdown_controller.js` quebra a seleção multi-mês no datepicker do popover `Personalizado` (`US-03`). |

---

## 3. Achados Bloqueantes (Obrigatórios Antes do Merge)

### BLOQ-01 — Popover `Personalizado` (`US-03`) fecha imediatamente ao navegar de mês/ano no Flatpickr
- **Responsável:** **Frontend**
- **Arquivos:**
  - `app/javascript/controllers/dropdown_controller.js` (linhas 54–60)
  - `app/views/dashboard/index.html.erb` (linhas 40–78)
  - `app/javascript/controllers/datepicker_controller.js` (linhas 48–64)
- **Descrição do Problema:**
  Os campos `start_date` e `end_date` dentro do popover `Personalizado` (`data-controller="dropdown"`) usam `data-controller="datepicker"`, que inicializa o Flatpickr sem `appendTo`. Por padrão (`vendor/javascript/flatpickr.js`), o calendário `.flatpickr-calendar` é montado diretamente em `document.body` — **fora** da subárvore DOM do elemento `dropdown`.
  Enquanto o clique em um dia (`selectDate`) executa `e.stopPropagation()`, **nenhum** controle de navegação temporal do Flatpickr (setas `<`/`>` `.flatpickr-prev-month` / `.flatpickr-next-month`, seletor de mês `.flatpickr-monthDropdown-months` e controles de ano `.cur-year`) interrompe a propagação do clique. Assim, ao tentar escolher uma data de outro mês (cenário principal do intervalo personalizado de até 365 dias), o clique borbulha até `document`, executa `dropdown_controller.js#handleOutsideClick`, avalia `!this.element.contains(event.target)` como verdadeiro e **fecha o popover `Personalizado` instantaneamente**.
- **Critério Violado:** `PRD-002 · US-03` (*"Quando o painel de datas se abre, então pode escolher data inicial e final com datepicker acessível e aplicar o filtro mantendo a regra máxima de 365 dias"*).
- **Correção Recomendada:**
  1. Em `app/javascript/controllers/dropdown_controller.js#handleOutsideClick(event)`, ignorar cliques dentro de `.flatpickr-calendar`:
     ```javascript
     handleOutsideClick(event) {
       if (!this.isOpen()) return
       if (event.target.closest(".flatpickr-calendar")) return
       if (!this.element.contains(event.target)) {
         this.close()
       }
     }
     ```
  2. Em `dropdown_controller.js#close()`, fechar qualquer calendário Flatpickr aberto associado para evitar que fique órfão na viewport ao fechar o popover:
     ```javascript
     document.querySelectorAll(".flatpickr-calendar.open").forEach((cal) => {
       cal._flatpickr?.close()
     })
     ```
  3. Em `dropdown_controller.js#handleKeydown(event)`, evitar fechar o popover no `Escape` caso haja um `.flatpickr-calendar.open` (permitindo fechar primeiro o calendário e só no segundo `Escape` o popover).
  4. Validar no browser (Desktop e Mobile) selecionando um intervalo entre meses diferentes pelo calendário Flatpickr dentro do popover `Personalizado`.

---

## 4. Sugestões Não-Bloqueantes (Melhorias Opcionais / Backlog)

### SUG-01 — Entidade HTML `&larr;` renderizada literalmente em `/admin/users/:id` e `.html_safe` redundante (Frontend / i18n)
- **Arquivos:** `app/views/admin/users/show.html.erb:5`, `app/views/transactions/new.html.erb:8`, `config/locales/pt-BR.yml:289,522`, `config/locales/en.yml:239,472`, `app/views/shared/_pagination.html.erb`, `app/views/admin/dashboard/index.html.erb:86`.
- **Detalhe:** `admin.users.back_to_users` contém `"&larr; Voltar para Usuários"`, mas não termina em `_html` e é renderizado sem `.html_safe` em `admin/users/show.html.erb:5`, exibindo literalmente `&larr;` na UI (comportamento herdado de `master`, tocado neste diff). Substituir `&larr;` por `←` Unicode em `back_to_users` e `transactions.new.back_to_dashboard` corrige o bug visual e elimina o `.html_safe` em `transactions/new.html.erb:8`. Nas chaves `*_html` (`previous_html`, `next_html`, `showing_html`, `view_all_html`), o `.html_safe` explícito é redundante porque o helper `t()` do Rails já retorna `ActiveSupport::SafeBuffer`.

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

### SUG-05 — Micro-otimizações em Stimulus (`chart_controller.js` e `drawer_controller.js`) (Frontend)
- **Arquivos:**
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
- [x] **Evidências automatizadas reexecutadas na auditoria:** `bundle exec rspec` (`473 examples, 0 failures`) e `bundle exec rubocop` (`100 files inspected, no offenses detected`).
