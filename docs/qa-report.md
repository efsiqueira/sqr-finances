# Relatório de QA — Modernização UI/UX (`PRD-002` / `TS-002` / `UI-SPEC-002`)

- **Veredito Final:** **APROVADO** *(Revalidação pós-correção de `BUG-01` e `BUG-02`)*
- **Data:** 2026-12-22
- **Responsável:** Tester / QA (SDET Sênior)
- **Task Artia:** `34307238` — *[QA] Validação E2E, Responsividade (Desktop/Mobile), Light/Dark, i18n, WCAG AA e Regressão RSpec* (Épico `6859370`)
- **Branch / Commits Validados:** `feat/ui-ux-modernization-prd-002` (`aeb0d51`, `08d2744`, `b6245c6`, `e6acad9`, `7ff494e`)

---

## 1. Resumo Executivo

A implementação da modernização de UI/UX cumpre integralmente os critérios de aceite do `PRD-002`, `UI-SPEC-002`, `TS-002` e `docs/api-contract.md` (Design System Light/Dark sem clichês de IA, header `h-9` harmonizado, toolbar temporal + popover `Personalizado`, Floating Sheet Desktop e Bottom Sheet Mobile + FAB, validação HTTP `422`, extrato Single-DOM Grid sem scroll duplo no desktop e sem overflow horizontal no mobile `360px`–`390px`, Smart Flip na última linha, paridade PT-BR/EN e painel Admin de 7 colunas).

Na rodada inicial (commit `e6acad9`), a entrega foi reprovada por `BUG-01` (quebra do layout flex do Drawer na 2ª abertura após Turbo Stream `replace`) e `BUG-02` (violação WAI-ARIA `aria-hidden` com foco retido ao fechar o Drawer). Após as correções aplicadas no commit `7ff494e`, ambos os bugs foram **revalidados com sucesso** tanto na suíte automatizada RSpec quanto em navegador real (Desktop `1440x900` e Mobile `360x640`). A entrega está **APROVADA**.

---

## 2. Evidências de Execução Automatizada e E2E (Revalidação Pós-`7ff494e`)

| Verificação | Comando / Ambiente | Resultado |
|---|---|---|
| **Build Tailwind CSS v4** | `bundle exec rails tailwindcss:build` | **PASS** (`tailwindcss v4.3.3`, concluído em `130ms`, 0 erros) |
| **Suíte RSpec Completa (Baseline + Specs QA)** | `bundle exec rspec` | **PASS** (**473 exemplos, 0 falhas, 0 pendentes** — 3 guards de regressão de `BUG-01` verdes) |
| **Linting RuboCop** | `bundle exec rubocop` | **PASS** (`100 files inspected, no offenses detected`) |
| **Paridade i18n (`pt-BR` ↔ `en`)** | Script Ruby comparando `config/locales/*.yml` | **PASS** (0 chaves faltantes de aplicação) |
| **Auditoria Estática Anti-IA** | `grep` em `app/views/` (`bg-gradient-`, `animate-pulse`, `text-[9..11]px`, `max-h-[calc(100vh`, `colspan="6"`) | **PASS** (0 ocorrências em código de produção) |
| **E2E Browser Real — Desktop (`1440x900`)** | Puma local + Chromium (`openbot_browser`) | **PASS** (`BUG-01` e `BUG-02` corrigidos; 2ª abertura pós-`PATCH` com `gapFooterToPanelBottom: 1px`; 0 alertas WAI-ARIA) |
| **E2E Browser Real — Mobile (`360x640` e `390x844`)** | Puma local + Chromium (`openbot_browser`) | **PASS** (`BUG-01` e `BUG-02` corrigidos; 2ª abertura pós-`POST` e pós-`PATCH` em `/recurrences` com `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`) |

---

## 3. Matriz de Critérios de Aceite (`PRD-002` / `UI-SPEC-002`)

| Critério | Status | Evidência Observada |
|---|---|---|
| **US-01:** Tokens Light/Dark (`Ice Slate` / `Obsidian Azure`), sem gradientes / `animate-pulse` | **APROVADO** | Light (`#F4F7FB`, `#164EC4`, `#0F172A`) e Dark (`#090E17`, `#5390FF`, `#F1F5F9`) validados em runtime via `getComputedStyle`. Zero gradientes/pulse. |
| **US-02:** Header `h-9` (`36px`) alinhado (logado e deslogado) + Menu de Conta + Bottom Bar `>= 44px` | **APROVADO** | `themeBtnHeight: 36px`, `accountBtnHeight: 36px`; `/login` controles `h-9`; Bottom Bar com alvos `>= 44x44px` e `safe-area-bottom`. |
| **US-03:** Toolbar Temporal + Popover `Personalizado` sob demanda + `< >` + `Hoje` | **APROVADO** | Popover oculto por padrão, abre ao clicar com `start_date`/`end_date`, fecha com `Escape`; limite de 365 dias validado via RSpec. |
| **US-04:** Hierarquia de KPIs + Gráficos responsivos (Donut com legenda externa) + sincronia Dark/Light | **APROVADO** | 4 cards com `tabular-nums`, Saldo Acumulado em destaque, canvas Donut isolado (`h-48 sm:h-52`) e `chart_controller.js` lendo tokens CSS. |
| **US-05:** Floating Sheet Desktop (`456px`, `16px` offset, `24px` radius, backdrop `fixed inset-0`) + Bottom Sheet Mobile (`28px` topo) + FAB + `422` | **APROVADO** | 1ª e 2ª aberturas pós-`PATCH /transactions/:id` preservam `flex flex-col flex-1 min-h-0` (`panelWidth: 456px`, `panelTop: 16px`, `panelBottom: 884px`, `footerBottom: 883px`, `gap: 1px`). Fechamento devolve foco ao gatilho antes de `aria-hidden="true"` com 0 avisos no console. |
| **US-06:** Recorrências Full-Width + Drawer / Bottom Sheet Unificado + FAB Mobile | **APROVADO** | Lista full-width sem overflow em `360px`. 2ª abertura do Bottom Sheet pós-`POST /recurrences` e pós-`PATCH /recurrences/:id` em `360x640` preserva `flex flex-col flex-1 min-h-0` (`panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`). |
| **US-07:** Extrato Single-DOM Grid sem scroll duplo desktop, cards mobile sem scroll horizontal, filtros colapsáveis e Smart Flip | **APROVADO** | `tbodyOverflowY: visible`, `tbodyMaxHeight: none`; zero overflow horizontal em `390px` e `360px`; filtros mobile colapsam/expandem com `aria-expanded`; Smart Flip na última linha aplicou `bottom-full` mantendo menu 100% dentro da viewport. |
| **US-08:** Auth (`/login`, `/signup`), Modal de Perfil e Admin (7 colunas + `colspan="7"` + i18n) | **APROVADO** | Inputs `16px` no mobile em Login, Cadastro, Perfil e Drawers; Admin com 7 colunas, `colspan="7"` no vazio e sem acento roxo. |
| **i18n PT-BR ↔ EN** | **APROVADO** | Alternância via Menu de Conta atualiza `html[lang="en"]`, textos e moeda (`R$` ↔ `$`) sem `translation missing`. |

---

## 4. Histórico de Bugs e Revalidação

### BUG-01 [RESOLVIDO / REVALIDADO] — `turbo_stream.replace` removia classes `flex flex-col flex-1 min-h-0` dos Turbo Frames de Drawer

- **Correção Aplicada (`7ff494e`):** `turbo_stream.replace` substituído por `turbo_stream.update` em `app/views/transactions/update.turbo_stream.erb`, `app/views/recurrences/create.turbo_stream.erb` e `app/views/recurrences/update.turbo_stream.erb`.
- **Revalidação Automatizada:** Os 3 specs de regressão em `spec/requests/ui_ux_modernization_spec.rb` (antes `pending`) executaram e passaram (`473 examples, 0 failures`).
- **Revalidação E2E (Browser Real):**
  - **Desktop `1440x900` (`PATCH /transactions/:id` + 2ª abertura):** `#transaction_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 884px`, `footerBottom: 883px`, `gapFooterToPanelBottom: 1px` *(antes: `353px`)*.
  - **Mobile `360x640` (`POST /recurrences` + 2ª abertura):** `#recurrence_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false` *(antes: `submitBottom: 792px`, cortado `152px` abaixo da viewport)*.
  - **Mobile `360x640` (`PATCH /recurrences/:id` + 2ª abertura):** `#recurrence_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`.

---

### BUG-02 [RESOLVIDO / REVALIDADO] — Violação `aria-hidden` com elemento descendente focado ao fechar o Drawer

- **Correção Aplicada (`7ff494e`):** `app/javascript/controllers/drawer_controller.js#close()` devolve o foco ao `returnFocusElement` (com `{ preventScroll: true }`) e aplica `blur()` se algum descendente ainda retiver foco **antes** de definir `aria-hidden="true"`.
- **Revalidação E2E (Browser Real):**
  - Fechamento via `Escape` e via submit em Desktop (`1440x900`) e Mobile (`360x640`): `ariaHidden: "true"`, `activeInsideDrawer: false`, foco restaurado no elemento gatilho (`Nova Transação` / FAB `Nova Recorrência`) e `0` avisos/erros no console (`diagnostics: []`).

---

## 5. Observações Não-Bloqueantes (Backlog Futuro / Baixa Prioridade)

- **OBS-01 (Baixo — Frontend):** `app/views/shared/_custom_select.html.erb` (campo `Frequência` do Drawer de Recorrências) e `app/javascript/controllers/custom_select_controller.js` ainda utilizam classes legadas (`bg-white dark:bg-slate-800 border-slate-300 text-sm rounded-lg`) em vez dos tokens semânticos (`bg-surface-card border-border-default rounded-xl`) e não aplicam Smart Flip.
- **OBS-02 (Baixo — Frontend):** `app/views/shared/ui/_flash_toast.html.erb`, `app/views/shared/ui/_empty_state.html.erb` e `app/views/transactions/new.html.erb` ainda contêm classes Tailwind legadas (`slate-*`, `emerald-*`, `rose-*`, `blue-*`) em vez de 100% tokens CSS.
