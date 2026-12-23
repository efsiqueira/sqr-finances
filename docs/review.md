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
