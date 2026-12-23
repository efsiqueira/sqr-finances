# Relatório de Code Review: PR-1 — Fundação de Billing, Assinaturas e `ManualGateway` (`TS-003`)

- **Veredito:** **APROVADO** *(0 bloqueios; liberação de push/PR condicionada ao encerramento do QA funcional em paralelo)*
- **Data:** 2026-12-23
- **Branch / Principal:** `feat/billing-foundation-manual-gateway` (`dd0732c`) -> `origin/master` (`4e2190a`) (sincronizada: sim; sem empilhamento: sim)
- **Spec de referência:** `docs/tech-specs/TS-003-tela-planos-troca-plano-billing.md` (Seções 3, 5 e 6)
- **Arquivos de código de produção no diff:** **13** (13/13 previstos na `TS-003` para o PR-1; exclui 12 arquivos de `spec/`)
- **Gates prévios:** QA funcional (`em andamento em paralelo` conforme Orquestrador) | Design QA (`N/A` — entrega backend sem telas novas; apenas tokens semânticos em `plan_badge`)

---

## 1. Critérios Auditados

| Critério | Status | Síntese |
| :--- | :--- | :--- |
| Escopo, Tamanho do PR e Higiene Git | **Aprovado** | Exatamente 13 arquivos de produção (100% aderente à Seção 5 da `TS-003`) + 12 specs/factories; 0 arquivos fora de escopo; 0 sobreposição com PR-2/PR-3; direto sobre `origin/master` (`4e2190a`); sem segredos. |
| Segurança e Permissões/Isolamento | **Aprovado** | `Billing::ChangePlanService` valida ator por origem (`self_service` exige `actor == user` + `target_plan.active?`; `admin` exige `actor.admin?` + `reason` obrigatório <= 500 chars); `TelemetryService.capture` roda pós-commit sem `reason`/PII; `plan_badge` sem `.html_safe` e com contraste WCAG AA em Light/Dark; Brakeman `0 warnings`, `importmap audit` `0 vulns`. |
| Integridade, Concorrência e Migrations | **Aprovado** | Índice parcial único `uq_subscriptions_user_active` + `CHECK` constraints em `subscriptions` e `plan_change_logs`; `PlanChangeLog#readonly?` garante append-only sem quebrar `user.destroy!` (`dependent: :delete_all` / `:nullify`); `user.with_lock` + `expected_from_plan_id` garantem atomicidade, detecção de conflito (`:conflict`) e idempotência (`:noop`); migration aditiva com backfill idempotente (inclusive fallback `plan_id IS NULL -> free`) e `down` reversível validada em banco isolado. |
| Arquitetura (Troca de Gateway), Contratos e CI | **Aprovado** | Port & Adapter (`Billing::Gateway`, `Billing::Gateway::Response`, `Billing::Gateways::ManualGateway`, `Billing::Result`, `Billing::PlanDiff`) alinhado à `TS-003` / ADRs `016`–`019`; CI verde em ambiente isolado (Ruby `3.3.14`, RuboCop `127/0`, Tailwind `99ms`, RSpec `627 examples, 0 failures`). Notas arquiteturais para a Fase 2 (gateways pagos) registradas na Seção 3. |

---

## 2. Achados Bloqueantes

- **Nenhum.**

---

## 3. Sugestões Não-Bloqueantes (Melhorias & Preparação para Fase 2)

- **SUG-01 — Transição de contas `manual` ao ativar gateway pago (`app/models/user.rb:128-133`, `app/services/billing/change_plan_service.rb:46,174`):**
  - `User#ensure_initial_subscription` grava `provider: Subscription::DEFAULT_PROVIDER` (`"manual"`), e `ChangePlanService` resolve sempre `Billing::Gateway.for(active_subscription.provider)`.
  - Embora aderente ao desenho da Fase 1 na `TS-003`, na Fase 2 (ao definir `BILLING_PROVIDER=asaas` ou `stripe`) usuários novos e existentes continuariam roteados para `ManualGateway` em upgrades pagos.
  - **Recomendação para Fase 2:** centralizar resolução do provider padrão em `Billing::Gateway.default_provider` e permitir transição explícita `manual -> <gateway_pago>` (ou injeção opcional `gateway:` em `ChangePlanService`) ao migrar para planos pagos.
- **SUG-02 — Fluxos assíncronos de checkout, `idempotency_key` e lock durante I/O (`app/services/billing/change_plan_service.rb:25-98`):**
  - `ChangePlanService` ainda não aceita/repassa `idempotency_key:` para `gateway.change_plan`, executa a chamada do gateway dentro de `user.with_lock` (sem impacto no `ManualGateway`, mas manteria lock/conexão abertos durante chamadas HTTP na Fase 2) e efetiva `user.plan = target_plan`, reset de `custom_features` e `PlanChangeLog` independentemente de `gateway_response.status` (ex.: `"pending_payment"` com `checkout_url`).
  - **Recomendação para Fase 2:** ao plugar gateway real, propagar `idempotency_key`, evitar HTTP externo dentro do lock de banco e só efetivar troca de plano/log quando o status for confirmado (`active` ou via webhook).
- **SUG-03 — Normalização e unicidade em `Subscription` (`app/models/subscription.rb:18-24`):**
  - A tabela possui índice único parcial `uq_subscriptions_provider_external_id` (`WHERE external_subscription_id IS NOT NULL`), mas o model não normaliza `external_subscription_id` (`strip.presence`) nem `provider` (`strip.downcase`) e não valida `uniqueness: { scope: :provider }, allow_nil: true`. Um adapter futuro passando string vazia `""` em `external_subscription_id` causaria `RecordNotUnique` no PostgreSQL.
  - Para `source` em `%w[webhook system]` em `app/services/billing/change_plan_service.rb:119-135`, vale também validar defensivamente `actor.nil? || actor.is_a?(User)`.
- **SUG-04 — Indentação de blocos `describe` em specs (`spec/models/plan_spec.rb:138-187`, `spec/models/user_spec.rb:393-422`):**
  - Os novos blocos `describe` adicionados ao fim desses dois arquivos ficaram no nível 0 de indentação dentro de `RSpec.describe`. O RuboCop Omakase não acusa ofensa, mas indentar 2 espaços melhora a consistência e legibilidade.

---

## 4. Evidências de Validação (Worktree + Banco Isolados — Sem Impacto no QA nem na Porta 3002)

- **Ambiente:** `git worktree` temporário em `dd0732c` + banco PostgreSQL isolado `sqr_finances_cr_billing_pr1` + Redis DB `2`, imagem `sqr-finances-web` (Ruby `3.3.14`, Rails `8.1.4.1`). Worktree e banco temporários removidos ao final; árvore principal (`master`) e contêiner `sqr_finances_web` (`:3002`) preservados intactos.
- **Brakeman (`bin/brakeman --no-pager`):** `0 errors, 0 security warnings`.
- **Importmap (`bin/importmap audit`):** `No vulnerable packages found`.
- **RuboCop (`bin/rubocop`):** `127 files inspected, no offenses detected`.
- **Tailwind CSS (`bundle exec rails tailwindcss:build`):** `tailwindcss v4.3.5`, `Done in 99ms`; classes `border-brand-primary/25`, `border-warning-fg/25` e `bg-brand-soft-bg` presentes no bundle compilado.
- **Migration + Backfill + Rollback + Seeds:**
  - `db:migrate` a partir de `20261107011630` com dados legados: `plans` ordenados (`free: 10`, `pro: 20`, `enterprise: 30`) e backfill validado para usuário com `plan_id` (`pro`) e usuário com `plan_id = NULL` (fallback `free`).
  - `db:rollback STEP=1` (`0.0254s`) + re-`db:migrate` (`0.0890s`) + `db:seed` (2x idempotente) + `db:schema:load`: todos OK.
- **RSpec (`bundle exec rspec`):** **`627 examples, 0 failures`** (`12.38s`).
