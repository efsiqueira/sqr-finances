# Relatório de QA — Modernização UI/UX (`PRD-002` / `TS-002` / `UI-SPEC-002`)

- **Veredito Final:** **REPROVADO**
- **Data:** 2026-12-22
- **Responsável:** Tester / QA (SDET Sênior)
- **Task Artia:** `34307238` — *[QA] Validação E2E, Responsividade (Desktop/Mobile), Light/Dark, i18n, WCAG AA e Regressão RSpec* (Épico `6859370`)
- **Branch / Commits Validados:** `feat/ui-ux-modernization-prd-002` (`aeb0d51`, `08d2744`, `b6245c6`)

---

## 1. Resumo Executivo

A implementação da modernização de UI/UX cumpre quase integralmente o `PRD-002`, `UI-SPEC-002`, `TS-002` e `docs/api-contract.md` (Design System Light/Dark sem clichês de IA, header `h-9` harmonizado, toolbar temporal + popover `Personalizado`, extrato Single-DOM Grid sem scroll duplo no desktop e sem overflow horizontal no mobile `360px`–`390px`, Smart Flip na última linha, validação HTTP `422`, paridade PT-BR/EN e painel Admin de 7 colunas).

Entretanto, a validação E2E em navegador real identificou **1 bug bloqueante (Severidade Alta)** nos templates Turbo Stream de Transações e Recorrências que quebra o layout do **Drawer / Bottom Sheet** na segunda abertura (cortando completamente os botões `Cancelar` / `Salvar` no mobile `360x640` e descolando o rodapé em `353px` no desktop `1440x900`), além de **1 bug médio de acessibilidade WCAG/WAI-ARIA** no fechamento do Drawer. Por conta do bug bloqueante funcional/responsivo, a entrega está **REPROVADA** até correção e revalidação.

---

## 2. Evidências de Execução Automatizada e E2E

| Verificação | Comando / Ambiente | Resultado |
|---|---|---|
| **Build Tailwind CSS v4** | `bundle exec rails tailwindcss:build` | **PASS** (`tailwindcss v4.3.3`, concluído em ~134ms, 0 erros) |
| **Suíte RSpec (Baseline + Novos Specs QA)** | `bundle exec rspec` | **473 exemplos, 0 falhas, 3 pendentes** (3 guards de regressão para `BUG-01` em `spec/requests/ui_ux_modernization_spec.rb`) |
| **Linting RuboCop** | `bundle exec rubocop` | **PASS** (0 offenses) |
| **Paridade i18n (`pt-BR` ↔ `en`)** | Script Ruby comparando `config/locales/*.yml` | **PASS** (0 chaves faltantes de aplicação; apenas chaves Rails nativas de `date`/`time` que possuem fallback padrão em `en`) |
| **Auditoria Estática Anti-IA** | `grep` em `app/views/` (`bg-gradient-`, `animate-pulse`, `text-[9..11]px`, `max-h-[calc(100vh`, `colspan="6"`) | **PASS** (0 ocorrências em código de produção) |
| **E2E Browser Real — Desktop (`1440x900`)** | Puma local + Chromium (`openbot_browser`) | **FALHA em `BUG-01` e `BUG-02`** (demais critérios aprovados) |
| **E2E Browser Real — Mobile (`390x844` e `360x640`)** | Puma local + Chromium (`openbot_browser`) | **FALHA em `BUG-01`** (overflow `0px`, inputs `16px`, FAB e Bottom Bar `>= 44px` aprovados) |

---

## 3. Matriz de Critérios de Aceite (`PRD-002` / `UI-SPEC-002`)

| Critério | Status | Evidência Observada |
|---|---|---|
| **US-01:** Tokens Light/Dark (`Ice Slate` / `Obsidian Azure`), sem gradientes / `animate-pulse` | **APROVADO** | Light (`#F4F7FB`, `#164EC4`, `#0F172A`) e Dark (`#090E17`, `#5390FF`, `#F1F5F9`) validados em runtime via `getComputedStyle`. Zero gradientes/pulse. |
| **US-02:** Header `h-9` (`36px`) alinhado (logado e deslogado) + Menu de Conta + Bottom Bar `>= 44px` | **APROVADO** | `themeBtnHeight: 36px`, `accountBtnHeight: 36px`; `/login` controles `h-9`; Bottom Bar com alvos `>= 44x44px` e `safe-area-bottom`. |
| **US-03:** Toolbar Temporal + Popover `Personalizado` sob demanda + `< >` + `Hoje` | **APROVADO** | Popover oculto por padrão, abre ao clicar com `start_date`/`end_date`, fecha com `Escape`; limite de 365 dias validado via RSpec. |
| **US-04:** Hierarquia de KPIs + Gráficos responsivos (Donut com legenda externa) + sincronia Dark/Light | **APROVADO** | 4 cards com `tabular-nums`, Saldo Acumulado em destaque, canvas Donut isolado (`h-48 sm:h-52`) e `chart_controller.js` lendo tokens CSS. |
| **US-05:** Floating Sheet Desktop (`456px`, `16px` offset, `24px` radius, backdrop `fixed inset-0`) + Bottom Sheet Mobile (`28px` topo) + FAB + `422` | **REPROVADO (`BUG-01`, `BUG-02`)** | 1ª abertura perfeita (`456px`, `top/bottom: 16px`, `radius: 24px`, `422` mantém Drawer aberto e preserva `title`/`amount`). **Quebra na 2ª abertura após `PATCH /transactions/:id` (`BUG-01`)** e gera violação `aria-hidden` ao fechar (`BUG-02`). |
| **US-06:** Recorrências Full-Width + Drawer / Bottom Sheet Unificado + FAB Mobile | **REPROVADO (`BUG-01`)** | Lista full-width sem coluna lateral e sem overflow em `360px`. **Quebra na 2ª abertura do Bottom Sheet após `POST /recurrences` ou `PATCH /recurrences/:id` (`BUG-01`)**, cortando botões `Cancelar`/`Salvar` em `360x640`. |
| **US-07:** Extrato Single-DOM Grid sem scroll duplo desktop, cards mobile sem scroll horizontal, filtros colapsáveis e Smart Flip | **APROVADO** | `tbodyOverflowY: visible`, `tbodyMaxHeight: none`; zero overflow horizontal em `390px` e `360px`; filtros mobile colapsam/expandem com `aria-expanded`; Smart Flip na última linha aplicou `bottom-full` mantendo menu 100% dentro da viewport. |
| **US-08:** Auth (`/login`, `/signup`), Modal de Perfil e Admin (7 colunas + `colspan="7"` + i18n) | **APROVADO** | Inputs `16px` no mobile em Login, Cadastro, Perfil e Drawers; Admin com 7 colunas, `colspan="7"` no vazio e sem acento roxo. |
| **i18n PT-BR ↔ EN** | **APROVADO** | Alternância via Menu de Conta atualiza `html[lang="en"]`, textos e moeda (`R$` ↔ `$`) sem `translation missing`. |

---

## 4. Bugs Encontrados

### BUG-01 [BLOQUEANTE / ALTA] — `turbo_stream.replace` remove classes `flex flex-col flex-1 min-h-0` dos Turbo Frames de Drawer, quebrando o rodapé fixo e cortando botões no Mobile

- **Responsável Sugerido:** **Backend / Frontend** (views Turbo Stream)
- **Arquivos Suspeitos:**
  - `app/views/transactions/update.turbo_stream.erb` (linhas 5–9)
  - `app/views/recurrences/create.turbo_stream.erb` (linhas 2–6)
  - `app/views/recurrences/update.turbo_stream.erb` (linhas 3–7)
- **Passos para Reproduzir:**
  1. Acesse `/recurrences` em viewport mobile (`360x640`, ou qualquer celular com teclado virtual aberto) ou `/` em desktop (`1440x900`).
  2. Em `/recurrences`: toque no FAB (`+`), preencha uma nova recorrência válida e salve (`POST /recurrences` via Turbo Stream).
     *(Ou no Dashboard: clique em `Editar` em uma transação e salve via `PATCH /transactions/:id`.)*
  3. Sem recarregar a página, abra novamente o Drawer/Bottom Sheet (`+ Nova Recorrência` / FAB ou `+ Nova Transação`).
- **Resultado Esperado:**
  - `<turbo-frame id="recurrence_form_container">` e `<turbo-frame id="transaction_form_container">` preservam `class="flex flex-col flex-1 min-h-0"` (definido originalmente em `app/views/shared/ui/_drawer.html.erb:23`).
  - No mobile (`360x640`), o corpo do formulário rola internamente (`overflow-y-auto`) e o rodapé fixo (`Cancelar` / `Salvar`) permanece 100% visível dentro da viewport (`submitBottom <= 640px`).
  - No desktop (`1440x900`), o rodapé fixo permanece ancorado na base do Floating Sheet (`gap = 1px`).
- **Resultado Atual (Evidência E2E Real):**
  - `turbo_stream.replace` substitui o elemento `<turbo-frame>` por uma tag sem classes (`class=""`, `display: block`).
  - **Mobile `360x640`:** `panelBottom: 640px`, **`submitBottom: 792px`** (`submitVisibleInViewport: false`, `submitClippedByPanel: true`). Os botões `Cancelar` e `Salvar` ficam **152px abaixo da tela e cortados pelo `overflow-hidden` do Bottom Sheet**, impedindo o usuário de salvar ou cancelar sem dar reload na página.
  - **Desktop `1440x900`:** `gapFooterToPanelBottomAfter: 353px` (rodapé descolado no meio do Floating Sheet com 353px de espaço vazio abaixo).
- **Causa Raiz e Direção de Correção:**
  - Usar `turbo_stream.update "transaction_form_container"` / `turbo_stream.update "recurrence_form_container"` (exatamente como já faz `app/views/transactions/create.turbo_stream.erb:5`), ou preservar explicitamente `class: "flex flex-col flex-1 min-h-0"` na tag `turbo_frame_tag`.
  - Guards automatizados criados em `spec/requests/ui_ux_modernization_spec.rb` (remover `pending` após a correção).

---

### BUG-02 [MÉDIO — Acessibilidade WCAG / WAI-ARIA] — Violação `aria-hidden` com elemento descendente focado ao fechar o Drawer

- **Responsável Sugerido:** **Frontend**
- **Arquivo Suspeito:** `app/javascript/controllers/drawer_controller.js` (linhas 69–91)
- **Passos para Reproduzir:**
  1. Abra o Drawer de Transações (`+ Nova Transação`). O foco vai automaticamente para `input[name="transaction[title]"]`.
  2. Pressione `Escape` (ou clique no backdrop) para fechar o Drawer.
- **Resultado Esperado:**
  - O foco é devolvido ao elemento gatilho (`returnFocusElement`) ou removido do descendente **antes** de aplicar `aria-hidden="true"` no container do Drawer, sem avisos/bloqueios WAI-ARIA no console.
- **Resultado Atual (Evidência Console Chromium):**
  - Console reporta: `Blocked aria-hidden on an element because its descendant retained focus. The focus must not be hidden from assistive technology users.`
  - Motivo: `this.element.setAttribute("aria-hidden", "true")` executa imediatamente na linha 72, enquanto `this.returnFocusElement.focus()` só executa dentro do `setTimeout(..., 280)` na linha 88.

---

## 5. Observações Não-Bloqueantes (Melhorias Recomendadas)

- **OBS-01 (Baixo — Frontend):** `app/views/shared/_custom_select.html.erb` (usado no campo `Frequência` do Drawer de Recorrências) e `app/javascript/controllers/custom_select_controller.js` ainda utilizam classes legadas (`bg-white dark:bg-slate-800 border-slate-300 text-sm rounded-lg`) em vez dos tokens semânticos (`bg-surface-card border-border-default rounded-xl`) e não aplicam Smart Flip. Não dispara auto-zoom no iOS por ser `<button>`.
- **OBS-02 (Baixo — Frontend):** `app/views/shared/ui/_flash_toast.html.erb`, `app/views/shared/ui/_empty_state.html.erb` e `app/views/transactions/new.html.erb` ainda contêm classes Tailwind legadas (`slate-*`, `emerald-*`, `rose-*`, `blue-*`) em vez de 100% tokens CSS (`--positive-*`, `--negative-*`, `--fg-*`, `--surface-*`).
