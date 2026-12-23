# Relatório de Code Review: PR-2 — Tela de Planos Self-Service, Drawer de Revisão e Navegação (`TS-003`)

- **Veredito:** **APROVADO** *(Re-revisão do delta `5b9637a..014cf67`: ano no histórico, drawer travado durante o envio e foco preservado após conflito; 0 bloqueios; liberação de push/PR sujeita à revalidação final de QA funcional e Design QA)*
- **Data:** 2026-12-23
- **Branch / Principal:** `feat/plans-self-service-ui` (`014cf67`) -> `origin/master` (`4456c78`) (sincronizada: sim; sem empilhamento: sim)
- **Spec de referência:** `docs/tech-specs/TS-003-tela-planos-troca-plano-billing.md` (Seções 3.4, 4.1–4.3, 5) e `planos-historias.md` (`US-01`, `US-02`, `US-04`)
- **Arquivos de código de produção no diff:** **16** (15 em `app/` + `config/routes.rb`; o delta atual não adiciona nenhum; exclui 2 locales, `docs/api-contract.md` e 4 specs; 0 sobreposição com PR-3)
- **Delta re-revisado (`5b9637a..014cf67`):** 7 arquivos (`drawer_controller.js`, `_history.html.erb`, `_review_drawer.html.erb`, `pt-BR.yml`, `en.yml`, `plans_spec.rb`, `subscriptions_spec.rb`)
- **Delta anterior (`56217ed..5b9637a`):** 9 arquivos (`subscriptions_controller.rb`, `drawer_controller.js`, `_current_plan_card.html.erb`, `_plan_cards.html.erb`, `_review_drawer.html.erb`, `pt-BR.yml`, `en.yml`, `plans_spec.rb`, `subscriptions_spec.rb`)

---

## 1. Critérios Auditados

| Critério | Status | Síntese |
| :--- | :--- | :--- |
| Escopo, Tamanho do PR e Higiene Git | **Aprovado** | Mantidos exatamente 15/15 arquivos de produção previstos na `TS-003` + 2 locales + `docs/api-contract.md` + 4 specs; 0 sobreposição com PR-3; direto sobre `4456c78`. |
| Foco e Acessibilidade do Drawer (`BUG-01`, `BUG-02`, `BUG-05`) | **Aprovado** | `drawer_controller.js` move o foco para o drawer na abertura e no `turbo:frame-load`, prende `Tab`/`Shift+Tab` nos elementos focáveis visíveis, restaura o foco ao gatilho ou ao fallback (`#current_plan_card` com `tabindex="-1"` / `data-drawer-focus-fallback` e `focus-visible:ring-2`) após substituição por Turbo Stream, sem regressão em Transações/Recorrências. Botão fechar do drawer ampliado para `44×44px` no mobile (`w-11 h-11 sm:w-9 sm:h-9`). |
| Conflito `422` e Segurança (`BUG-03`, `BUG-05`) | **Aprovado** | Ramo de conflito em `SubscriptionsController#update` recarrega `Current.user`, usa `:unprocessable_content` (422), sincroniza card atual, grade, comparativo, histórico e badges do header/sidebar via `background_sync_streams` (0 N+1, isolamento `Current.user`, `helpers.plan_badge` seguro sem `.html_safe`) e remove cópia duplicada em `billing.errors.plan_changed_concurrently` (`pt-BR` e `en`). |
| Layout Responsivo (`BUG-04`) | **Aprovado** | `_current_plan_card.html.erb` usa `grid-cols-2 sm:grid-cols-3` (`grid-cols-2` para off-grid) com `col-span-2 sm:col-span-1` no preço e `lg:whitespace-nowrap`, eliminando sobreposição em 360/390px; `_plan_cards.html.erb` separa título/descrição e preço/CTA em 2 linhas em `md` (768px) e centraliza/ajusta CTAs em `lg` (`1024px`, `lg:px-3 lg:text-[13px] xl:px-5 xl:text-sm`). |
| CI e Testes Isolados | **Aprovado** | Tailwind v4.3.5 `103ms` (todas as novas classes geradas), RuboCop `133 files / 0 offenses`, Brakeman `0 warnings`, `importmap audit` `0 vulns`, RSpec completo **`652 examples, 0 failures`** (`13.01s`). |
| Envio, foco e histórico (`014cf67`) | **Aprovado** | Fechar (X, Cancelar, `Escape`, fundo) fica travado só durante o envio e é liberado em sucesso, `422` e falha de rede; foco vai ao painel no envio e ao alerta no conflito; sem regressão de escopo nos drawers de Transações/Recorrências (não ligam `submit-start`); histórico com ano em `pt-BR` e `en`. |

---

## 2. Achados Bloqueantes

- **Nenhum.** *(BLOQ-01 resolvido em `56217ed`; BUG-01–BUG-05 do QA e SUG-01–SUG-04 da rodada 1 resolvidos em `5b9637a`.)*

---

## 3. Sugestões Não-Bloqueantes

- **SUG-01 (`app/javascript/controllers/drawer_controller.js:119-124,206-215`):** em caso de conflito concorrente `422` seguido de `Cancelar`/`Escape` (sem novo submit bem-sucedido), `background_sync_streams` substitui `#plans_grid` desconectando o gatilho original enquanto `restoreFallbackOnClose` segue `false`; avaliar acionar `focusFallbackElement()` sempre que `focusTarget` não estiver mais conectado, e reposicionar foco no drawer após `422` via `requestAnimationFrame(() => this.focusInitialElement())`.
- **SUG-02 (`app/controllers/subscriptions_controller.rb:92-108` vs `app/views/subscriptions/update.turbo_stream.erb`):** considerar extrair os 7 Turbo Streams compartilhados para um partial único para evitar drift futuro entre o fluxo de sucesso e o de conflito `422`.
- **SUG-03 (`app/javascript/controllers/drawer_controller.js`, `handleSubmitStart`):** se a requisição ficar pendurada sem resposta, o drawer permanece travado até o navegador desistir; considerar um tempo limite que libere o botão Cancelar.
- **Situação em `014cf67`:** da SUG-01, o foco no drawer após `422` foi resolvido; segue opcional o fallback quando o gatilho original foi substituído e o usuário cancela. SUG-02 segue aberta.

---

## 4. Evidências de Validação (Worktree + Postgres/Redis Isolados — Sem Impacto na Árvore Principal nem na Porta 3002)

- **Rodada 1 (`95a5077`):** Brakeman `0 warnings`, `importmap audit` `0 vulns`, RuboCop `133 files / 0 offenses`, Tailwind v4.3.5 `124ms`, RSpec **`650 examples, 0 failures`** (`14.24s`).
- **Re-revisão 1 (`56217ed`):** locales `billing.errors.*` (`8/8` em `pt-BR`/`en`); RuboCop `1/0`; RSpec direcionado **`41 examples, 0 failures`** (`2.29s`).
- **Re-revisão 2 (`56217ed..5b9637a`):** Tailwind v4.3.5 `103ms` (`col-span-2`, `focus-visible:ring-2`, `lg:px-3`, `lg:text-[13px]`, `w-11`, `xl:px-5` presentes no build), RuboCop `133 files / 0 offenses`, Brakeman `0 warnings`, `importmap audit` `0 vulns`, RSpec completo em Postgres + Redis efêmeros **`652 examples, 0 failures`** (`13.01s`). Containers/redes temporários removidos; árvore principal e `:3002` intocados.
- **Re-revisão 3 (`5b9637a..014cf67`):** cópia limpa do commit (`git archive`) com Postgres + Redis efêmeros: Tailwind v4.3.5 `98ms` (classes `group-disabled:*` e `disabled:*` presentes), RuboCop `133 files / 0 offenses`, Brakeman `0 warnings`, `importmap audit` `0 vulns`, RSpec **`655 examples, 0 failures`**; `node --check` e `git diff --check` ok. Comportamento do `drawer_controller.js` exercitado em navegador com página mínima (Turbo + Stimulus reais, envio lento simulado): sucesso, `422` e queda de rede conforme esperado. Não substitui o QA funcional na aplicação. Recursos temporários removidos.

---

# Relatório de Code Review: PR-3 — Admin: Filtro por Plano, Prévia de Impacto, Motivo Obrigatório, Histórico e Reconciliação (`TS-003` / `PEND-01`)

- **Veredito:** **APROVADO** *(Re-revisão do delta `95b073f..b4b37ab`: correção do selo "Novo plano" verificada sem outros conflitos `hidden`+`display`; 0 bloqueios; liberação de push/PR sujeita à aprovação final de QA funcional e Design QA)*
- **Data:** 2026-12-23
- **Branch / Principal:** `feat/admin-plan-change-impact-history` (`b4b37ab`) -> `origin/master` (`4456c78`) (sincronizada: sim; sem empilhamento: sim)
- **Spec de referência:** `docs/tech-specs/TS-003-tela-planos-troca-plano-billing.md` (Seções 3.3–3.4, 4.4, 5 — PR-3 + `PEND-01`) e `planos-historias.md` (`US-03`, `US-04`)
- **Arquivos de código de produção no diff:** **9** (9/9 previstos na `TS-003` atualizada; abaixo da meta ~10; **0 sobreposição de arquivos de produção com o PR-2**)
- **Último delta re-revisado (`95b073f..b4b37ab`):** 3 arquivos (`app/javascript/controllers/plan_override_controller.js`, `app/views/admin/users/_plan_management.html.erb`, `spec/requests/admin/users_spec.rb`)

---

## 1. Critérios Auditados

| Critério | Status | Síntese |
| :--- | :--- | :--- |
| Escopo, Tamanho do PR e Higiene Git | **Aprovado** | Exatamente 9/9 arquivos de produção previstos na `TS-003` (incluindo reconciliação `PEND-01`), 0 sobreposição de produção com PR-2, direto sobre `4456c78`, sem roxo nem gradientes no Admin, sem segredos. |
| Segurança e Autorização de Admin | **Aprovado** | Tripla barreira preservada (`AdminConstraint` + `Admin::BaseController#require_admin!` retornando `404` + validação `actor.admin?` em `Billing::ChangePlanService`); Strong Params sem privilégio indevido; Stimulus (`plan_override_controller.js`) sem `innerHTML`/XSS; Brakeman `0 warnings`, `importmap audit` `0 vulns`. |
| Integridade, Concorrência e Migration `PEND-01` | **Aprovado** | `BLOQ-01` resolvido em `95b073f` (guard inicial + re-verificação dentro de `@user.with_lock` em overrides e `reset_features`, HTTP `422` sem mutar `custom_features`); migration `PEND-01` idempotente e validada. |
| UI Lifecycle / Selo "Novo plano" (`b4b37ab`) | **Aprovado** | Alternância mutuamente exclusiva de `hidden` e `inline-flex` no SSR (`_plan_management.html.erb:104`) e no Stimulus (`plan_override_controller.js:97-98`), corrigindo a precedência de `.inline-flex` sobre `.hidden` no Tailwind v4; conferido que nenhum outro alvo com `hidden` no painel combina classes de `display`; guarda Nokogiri adicionada em `admin/users_spec.rb`. |
| Contratos (`api-contract`, `TS-003`), i18n e CI | **Aprovado** | `docs/api-contract.md` atualizado; paridade PT-BR/EN mantida; CI verde (Tailwind v4.3.5 `233ms`, RuboCop `0 offenses`, Brakeman `0 warnings`, RSpec completo `639/0` em `95b073f` + `admin/users_spec.rb` `26/0` em `b4b37ab`). |

---

## 2. Achados Bloqueantes

- **Nenhum.** *(`BLOQ-01` resolvido em `95b073f`; `BUG-01` do QA no selo "Novo plano" resolvido em `b4b37ab`.)*

---

## 3. Sugestões Não-Bloqueantes

- **SUG-01 (`app/views/admin/users/_plan_management.html.erb:104`):** no badge `Novo plano`, trocar `bg-brand-primary text-white` por `bg-brand-cta-bg text-white` para manter contraste WCAG AA (>= 4.5:1) no Dark Mode (`#FFFFFF` sobre `--brand-primary` `#5390FF` fica em ~3.16:1; sobre `--brand-cta-bg` `#1D56C8` fica em ~6.6:1).
- **SUG-02 (`db/migrate/20261223182000_reconcile_divergent_user_subscriptions.rb:19`):** a migration reconcilia apenas divergências em assinaturas ativas já existentes (`INNER JOIN subscriptions`), deixando eventual ausência de assinatura coberta pela migration do PR-1 e pela salvaguarda em runtime de `ChangePlanService` — manter essa premissa documentada.
- **SUG-03 (`app/controllers/admin/users_controller.rb:8`):** em `index`, `@available_plans = Plan.active.ordered` cobre o catálogo público; se no futuro existirem planos inativos/cortesia atribuídos a clientes, avaliar incluí-los no filtro do Admin.

---

## 4. Evidências de Validação (Worktree + Postgres/Redis Isolados — Sem Impacto na Árvore Principal nem na Porta 3002)

- **Rodada 1 (`4747819`):** Brakeman `0 warnings`, `importmap audit` `0 vulns`, RuboCop `129 files / 0 offenses`, Tailwind v4.3.5 `112ms`, migration `PEND-01` (`up` + rollback `down` + re-`up` idempotente), RSpec **`636 examples, 0 failures`** (`14.84s`).
- **Re-revisão 1 (`4747819..95b073f`):** RuboCop `2/0`, Brakeman `0 warnings`, RSpec completo **`639 examples, 0 failures`** (`12.78s`).
- **Re-revisão 2 (`95b073f..b4b37ab`):** delta de 3 arquivos (`+11/-1`); nenhum outro conflito `hidden`+`display` em `_plan_management.html.erb`/`plan_override_controller.js`; Tailwind v4.3.5 `233ms`, RuboCop `1 file / 0 offenses`, RSpec `spec/requests/admin/users_spec.rb` **`26 examples, 0 failures`** (`3.29s`) em Postgres efêmero. Containers/redes temporários removidos; árvore principal e `:3002` intocados.
