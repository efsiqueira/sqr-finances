# TS-003: Tela de Planos, Troca de Plano e Fundação de Billing (`sqr-finances`)

- **Status:** Aprovado para implementação (protótipo validado pelo usuário)
- **Data:** 2026-12-23
- **Base do repositório:** `master` @ `4e2190a`
- **Entradas consolidadas:**
  - Histórias de Usuário (`US-01` a `US-04`): `/home/efsiqueira/OpenBot/Shared/planos-historias.md`
  - Discovery Técnico: `/home/efsiqueira/OpenBot/Shared/planos-discovery-tecnico.md`
  - Discovery de Produto/UX: `/home/efsiqueira/OpenBot/Shared/planos-discovery-produto.md`
  - Protótipos aprovados (Desktop `1440px`, Tablet `1024px`/`768px`, Mobile `390px`, Light & Dark): `/home/efsiqueira/OpenBot/Shared/planos-prototipo/` (`01` a `16`)

---

## 1. Contexto do Repositório, Stack e CI

- **Stack:** Ruby `3.3.14` (`.ruby-version`), Rails `~> 8.1.4`, PostgreSQL 16 (schema `8.0`), Hotwire (`turbo-rails` + `stimulus-rails`), Importmap, Tailwind CSS 4 (`tokens.css` / `components.css`), Sidekiq 7 + Redis 7, Flipper (`FeatureFlags`), `TelemetryService` (PostHog + Lograge).
- **Autenticação e Isolamento (ADR-007 / ADR-008):** sessão própria (`Current.user`), booleano `users.admin` com `AdminConstraint` + `Admin::BaseController#require_admin!` retornando **HTTP 404** para não-admins. Modelo lógico de **conta individual** (`1 usuário = 1 conta e 1 assinatura ativa`).
- **Base existente de planos:** tabela `plans` (`free`, `pro`, `enterprise` no `db/seeds.rb`), `users.plan_id`, `users.custom_features` (`jsonb`), `Admin::UsersController` (`index`, `show`, `update`), `plan_override_controller.js` e `ApplicationHelper#plan_badge`.
- **Pipeline de CI (`.github/workflows/ci.yml`):** `bin/brakeman --no-pager`, `bin/importmap audit`, `bin/rubocop -f github`, `bundle exec rails tailwindcss:build`, `bundle exec rails db:test:prepare` e `bundle exec rspec`.

---

## 2. Decisões Aprovadas e Fora de Escopo

### Decisões Aprovadas
1. **Catálogo mantido:** exibir exatamente os 3 planos já cadastrados (`free`, `pro`, `enterprise`), usando nomes, descrições e preços do banco + `I18n` (`PT-BR` e `EN`), sem inventar preços ou novos planos.
2. **Self-service liberado sem cobrança:** usuário autenticado troca para qualquer plano ativo (inclusive `pro` e `enterprise`) em fluxo de 2 etapas com aviso explícito **"Sem cobrança agora"** e efetivação imediata via `ManualGateway`.
3. **Sem bloqueio de recursos nesta etapa:** `can_use_feature?` não impõe bloqueios nem cotas no app neste MVP. Recursos ainda não existentes no produto (`export_reports`, `custom_categories`) recebem tag discreta **"Em breve"** (*"Coming soon"*).
4. **Downgrade seguro (preservação de dados — ADR-002):** nenhuma movimentação ou recorrência é apagada; quando limites futuros forem ativados, dados excedentes permanecerão preservados em modo somente leitura.
5. **Limpeza de `custom_features` com aviso prévio:** qualquer troca de plano (self-service ou admin) reseta `users.custom_features` para `{}` atomicamente mediante aviso explícito antes da confirmação.
6. **Admin com prévia de impacto e motivo obrigatório:** `/admin/users` ganha filtro por plano e indicador de personalização; `/admin/users/:id` exibe prévia de impacto (delta de recursos + uso atual de movimentações/recorrências + alerta de `custom_features`) e exige motivo obrigatório (`422` se vazio).
7. **Histórico completo e imutável:** toda troca (`self_service` e `admin`, inclusive admin alterando o próprio plano) gera registro *append-only* em `plan_change_logs`.
8. **Navegação aprovada:** acesso via **Sidebar desktop**, **menu da conta no header mobile** e **modal `Editar Perfil`**. **Fora da barra inferior mobile (`_bottom_nav`)**.
9. **Sem toggle Mensal/Anual e sem Trial** na interface e no schema desta etapa.
10. **Fundação desacoplada de gateway:** provedor `manual` atrás da porta `Billing::Gateway` para plugar gateway real (Asaas / Stripe Brasil) na Fase 2 sem refatorar controllers, views ou regras de domínio.

### Fora de Escopo (Fases Futuras)
- Integração com gateways reais (Asaas, Stripe, Pagar.me, Mercado Pago, Efí), checkout, cartão, Pix, Boleto, faturas, NFS-e, coleta de CPF/CNPJ (`billing_customers`), webhooks (`billing_webhook_events`) e jobs de cobrança.
- *Enforcement* real de recursos ou limites numéricos por plano (`Billing::Entitlements` bloqueando controllers/serviços e *grace period* / *soft lock*).
- Toggle **Mensal / Anual**, descontos anuais, **Trial**, *proration*, downgrade agendado no fim do ciclo (`scheduled_plan_id`) e fluxo de cancelamento pago.
- Item de Planos na `_bottom_nav.html.erb` mobile.
- Contas multi-usuário / compartilhadas / workspaces.
- CRUD de planos ou edição de preços pelo Admin via UI.

---

## 3. Arquitetura, Dados, Contratos e ADRs

### 3.1 Fluxo de Camadas (Port & Adapter)

```mermaid
flowchart LR
  subgraph UI["Controllers & Hotwire Views"]
    PC["PlansController<br/>GET /plans · GET /plans/:key/review"]
    SC["SubscriptionsController<br/>PATCH /subscription"]
    AC["Admin::UsersController<br/>GET /admin/users · GET/PATCH /admin/users/:id"]
  end

  subgraph Domain["Domínio de Billing (app/services/billing/)"]
    PD["Billing::PlanDiff<br/>(Delta de recursos e alertas)"]
    CS["Billing::ChangePlanService<br/>(with_lock + TX + Auditoria)"]
    GW["Billing::Gateway (Port)<br/>ENV BILLING_PROVIDER || manual"]
  end

  subgraph Adapters["Adapters"]
    MG["Billing::Gateways::ManualGateway<br/>(Fase 1 — sem cobrança)"]
    FG["Asaas / Stripe Adapter<br/>(Fase 2 — futuro)"]
  end

  subgraph DB["PostgreSQL 16"]
    T[("plans · users<br/>subscriptions (UNIQUE ativa)<br/>plan_change_logs (append-only)")]
  end

  PC --> PD
  SC --> CS
  AC --> PD
  AC --> CS
  CS --> GW
  GW --> MG
  GW -.-> FG
  CS --> T
```

### 3.2 Modelagem de Dados e Migração Segura

1. **Evolução aditiva em `plans`:**
   - `active` (`boolean`, `null: false`, `default: true`) — controla visibilidade na grade pública self-service (permite suportar planos fora da grade pública/cortesia).
   - `sort_order` (`integer`, `null: false`, `default: 0`) — ordenação determinística (`free: 10`, `pro: 20`, `enterprise: 30` no backfill e `db/seeds.rb`).
   - `limits` (`jsonb`, `null: false`, `default: {}`) — reserva estrutural para quotas numéricas futuras (sem enforcement nesta etapa).
   - Constantes em `Plan`:
     - `BASE_FEATURES = %w[transactions_and_dashboard].freeze` (recurso essencial presente em todos os planos; junto às 5 chaves de `AVAILABLE_FEATURES`, compõe o total de **6 recursos** exibido no card resumo: Free `1 de 6`, Pro `4 de 6`, Enterprise `6 de 6`).
     - `COMING_SOON_FEATURES = %w[export_reports custom_categories].freeze` (exibe badge **"Em breve"**).

2. **Nova tabela `subscriptions` (fonte de verdade do ciclo de vida):**
   - `user_id` (`bigint`, FK `users`, `on_delete: :cascade`, `null: false`)
   - `plan_id` (`bigint`, FK `plans`, `on_delete: :restrict`, `null: false`)
   - `status` (`string`, `limit: 30`, `null: false`, `default: "active"`, `CHECK` em `%w[active trialing pending_payment past_due canceled]`)
   - `provider` (`string`, `limit: 50`, `null: false`, `default: "manual"`)
   - `external_subscription_id` (`string`, `limit: 120`, `null: true`)
   - `current_period_starts_at` (`datetime`, `null: false`)
   - `current_period_ends_at` (`datetime`, `null: true`)
   - `canceled_at` (`datetime`, `null: true`)
   - `timestamps`
   - **Constraint crítica (PostgreSQL):** índice parcial único `uq_subscriptions_user_active` em `user_id` `WHERE status IN ('active', 'trialing', 'pending_payment', 'past_due')`.
   - **Backfill na migration (reversível):** cria assinatura `active` / `provider: "manual"` / `current_period_starts_at: user.created_at` para todo `User` existente sem assinatura ativa; `User` adiciona `after_create :ensure_initial_subscription`.

3. **Nova tabela `plan_change_logs` (imutável / *append-only*):**
   - `user_id` (`bigint`, FK `users`, `on_delete: :cascade`, `null: false`)
   - `subscription_id` (`bigint`, FK `subscriptions`, `on_delete: :nullify`, `null: true`)
   - `from_plan_id` (`bigint`, FK `plans`, `on_delete: :restrict`, `null: false`)
   - `to_plan_id` (`bigint`, FK `plans`, `on_delete: :restrict`, `null: false`)
   - `changed_by_id` (`bigint`, FK `users`, `on_delete: :nullify`, `null: true`)
   - `source` (`string`, `limit: 20`, `null: false`, `CHECK` em `%w[self_service admin webhook system]`)
   - `reason` (`text`, `null: true` — obrigatório via validação quando `source == "admin"`, máx. 500 caracteres)
   - `custom_features_cleared` (`boolean`, `null: false`, `default: false`)
   - `previous_price_cents` (`integer`, `null: false`, `default: 0`)
   - `new_price_cents` (`integer`, `null: false`, `default: 0`)
   - `metadata` (`jsonb`, `null: false`, `default: {}` — guarda `provider` e snapshot `previous_custom_features` quando limpo)
   - `created_at` (`datetime`, `null: false`, sem `updated_at`)
   - Índices: `[:user_id, :created_at]` (`order: { created_at: :desc }`) e `:changed_by_id`.
   - Model `PlanChangeLog` bloqueia mutação/exclusão (`def readonly?; persisted?; end`).

### 3.3 Contrato dos Serviços de Domínio (`app/services/billing/`)

- **`Billing::Result` (`Data.define`):** `status` (`:ok | :noop | :conflict | :invalid`), `subscription`, `plan_change_log`, `error_code`, `error_message`, `checkout_url` (`nil` na Fase 1). Helpers `ok?`, `noop?`, `conflict?`, `invalid?`.
- **`Billing::Gateway` (Port):**
  - `Billing::Gateway.for(provider = nil)` resolve `provider.presence || ENV.fetch("BILLING_PROVIDER", "manual")` em um mapa explícito (`"manual" => Billing::Gateways::ManualGateway`).
  - Interface: `change_plan(subscription:, target_plan:, actor:, idempotency_key: nil)`, `cancel_subscription(subscription:, at_period_end: true)`, `sync_subscription(external_id:)`, `verify_and_parse_webhook(request:)`.
- **`Billing::Gateways::ManualGateway < Billing::Gateway`:** `change_plan` retorna sucesso imediato (`status: "active"`, `provider: "manual"`, sem cobrança nem chamada HTTP). `verify_and_parse_webhook` levanta `NotImplementedError`.
- **`Billing::PlanDiff.new(user:, target_plan:)`:**
  - Calcula `direction` (`:upgrade` se `target_plan.price_cents > from_plan.price_cents`, `:downgrade` se menor, `:same` se mesmo ID, `:lateral` se preço igual e ID diferente).
  - Calcula `gained_features` (`target_plan.features - current_plan.features`) e `lost_features` (`current_plan.features - target_plan.features`), preservando ordem de `Plan::AVAILABLE_FEATURES` e identificando `coming_soon?`.
  - Expõe `clears_custom_features?` (`user.custom_features_override?`) e `current_plan_off_grid?` (`!user.plan.active?`).
- **`Billing::ChangePlanService.call(user:, target_plan:, actor:, source:, reason: nil, expected_from_plan_id: nil)`:**
  1. Valida autorização e integridade:
     - `source == "self_service"` exige `actor == user` e `target_plan.active?`.
     - `source == "admin"` exige `actor&.admin?` e `reason.to_s.strip.present?` (máx. 500 chars).
  2. Executa dentro de `ActiveRecord::Base.transaction` com **`user.with_lock`** (`SELECT ... FOR UPDATE`):
     - Se `expected_from_plan_id.present?` e `user.plan_id.to_i != expected_from_plan_id.to_i`: retorna `Result.conflict(error_code: :plan_changed_concurrently)` sem mutar nada.
     - Se `user.plan_id == target_plan.id`: retorna `Result.noop(subscription: active_sub)` sem gravar log duplicado. *(No PR-3 / `PEND-01`, adicionar salvaguarda sob lock: se `active_subscription` estiver ausente ou com `plan_id != user.plan_id`, reconciliar `active_subscription.plan_id = user.plan_id` antes de retornar `:noop` para impedir divergência silenciosa).*
     - Garante `subscription` ativa (cria com `provider: "manual"` se ausente) e chama `Billing::Gateway.for(subscription.provider).change_plan(...)`.
     - Atualiza `subscription` (`plan: target_plan`, `status: "active"`, `current_period_starts_at: Time.current`), sincroniza `user.plan_id = target_plan.id`, e limpa `user.custom_features = {}` quando `had_custom_features`.
     - Cria `PlanChangeLog` imutável.
  3. Após commit, dispara `TelemetryService.capture("plan_changed", { from_plan: from_plan.key, to_plan: target_plan.key, source: source, custom_features_cleared: had_custom_features }, user: user)` (nunca envia `reason` nem PII ao PostHog).

### 3.4 Contratos de Rotas, Hotwire e Segurança

- **Self-service (sempre autenticado, escopo exclusivo em `Current.user` — nunca aceitar `user_id` via params):**
  - `GET /plans` (`PlansController#index`) → página completa com card do plano atual, grade de planos ativos, tabela comparativa, histórico da conta (`Current.user.plan_change_logs.recent_first`) e container `shared/ui/drawer` (`id: "plan_change_drawer"`, `frame_id: "plan_change_drawer_frame"`).
  - `GET /plans/:key/review` (`PlansController#review`) → retorna Turbo Frame `plan_change_drawer_frame` com delta (`Billing::PlanDiff`), avisos condicionais e form `PATCH /subscription` levando `target_plan_key` e `expected_from_plan_id`. Retorna `404` se `:key` não existir ou não for ativo.
  - `PATCH /subscription` (`SubscriptionsController#update`):
    - **Sucesso (`:ok`, HTTP `200` Turbo Stream):** `drawer_controller#handleSubmitEnd` fecha o drawer automaticamente; substitui `#current_plan_card`, `#plans_grid`, `#plans_comparison`, `#plans_history`; atualiza `#header_user_info`, `[data-profile-info]` e `[data-account-menu-plan-badge]`; faz `prepend` de toast em `#flash_messages`.
    - **Mesmo plano (`:noop`, HTTP `200` Turbo Stream):** fecha o drawer, ressincroniza as seções da tela e exibe toast informativo (*"Nada mudou — Você já está no plano X"*).
    - **Conflito concorrente (`:conflict`, HTTP `422` Turbo Stream):** mantém o drawer aberto (`event.detail.success === false`), re-renderiza `plan_change_drawer_frame` com o plano atual real recarregado, novo `expected_from_plan_id` e alerta inline `role="alert"` (*"O plano mudou enquanto você revisava"*).
- **Admin (protegido por `AdminConstraint` + `require_admin!` → `404` para não-admin):**
  - `GET /admin/users` → aceita `params[:plan]` (chave do plano, ex.: `free`, `pro`, `enterprise`) compondo com `q` e `role`, e exibe badge `Personalizado` quando `custom_features_override?`.
  - `GET /admin/users/:id` → carrega `@available_plans` (`Plan.ordered`), `@plan_change_logs` (`@user.plan_change_logs.includes(:from_plan, :to_plan, :changed_by).recent_first`), métricas de uso (`@transactions_count`, `@active_recurrences_count`) e renderiza card **"Plano e recursos"** + **"Histórico de alterações de plano"**.
  - `PATCH /admin/users/:id`:
    - Quando `target_plan_id != @user.plan_id`: chama `Billing::ChangePlanService` com `source: "admin"` e `reason` obrigatório; se `reason` ausente/inválido, renderiza `:show` com HTTP `422`, preservando `@selected_plan_id` e `@reason` e exibindo alerta no topo + erro inline no textarea (`role="alert"`).
    - Quando `target_plan_id == @user.plan_id` (ou `params[:reset_features]`): mantém o fluxo existente de personalização/reset de `custom_features` sem exigir troca de plano (acessado pelo disclosure *"Personalizar recursos individuais"*).
    - Admin alterando o próprio plano é permitido (registra `source: "admin"` via `/admin/users/:id` ou `source: "self_service"` via `/plans`).

### 3.5 ADRs Curtos

- **ADR-016 (Port & Adapter próprio `Billing::Gateway` em vez da gem `pay`):** evita acoplamento a 6+ tabelas `pay_*` centradas em Stripe/Paddle e facilita plugar gateways brasileiros (Asaas, Pagar.me, Stripe Brasil) na Fase 2 com troca de provedor sem migração de domínio.
- **ADR-017 (`subscriptions` como fonte de verdade com projeção em `users.plan_id`):** garante histórico, ciclo de vida e unicidade no PostgreSQL (`uq_subscriptions_user_active`) mantendo compatibilidade imediata com leituras existentes de `user.plan`.
- **ADR-018 (Imutabilidade e concorrência no banco):** `plan_change_logs` é *append-only* com snapshot de preços em centavos; toda troca passa por `user.with_lock` + validação de `expected_from_plan_id` para evitar duplicidade e condições de corrida.
- **ADR-019 (Tokens semânticos em `plan_badge`):** substitui cores Tailwind fixas em `ApplicationHelper#plan_badge` pelos tokens de `tokens.css`, garantindo paridade Penpot e contraste WCAG AA em Light/Dark sem roxo e sem gradientes.

---

## 4. Estados e Breakpoints por Tela (Paridade com Protótipos Aprovados)

Todos os layouts seguem `tokens.css` (Light/Dark, zero gradientes, zero `animate-pulse`, zero roxo no Admin), `Plus Jakarta Sans` + `Manrope`, `tabular-nums` em valores/datas, inputs `>= 16px` no mobile (`text-base md:text-sm`) e alvos touch `>= 44×44px` no mobile.

### 4.1 Tela de Planos (`/plans` — Protótipos `01`, `04`, `09`, `13`, `14`)

| Breakpoint | Shell e Navegação | Card Plano Atual | Grade dos 3 Planos | Matriz Comparativa | Histórico de Alterações |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Desktop (`1440px`, `xl:`)** | Sidebar fixa à esquerda com item **Planos** ativo (`aria-current="page"`) abaixo de *Recorrências* | Linha única: ícone + nome + badge `Ativo` + descrição à esquerda; 3 metadados (`Ativo desde`, `Recursos incluídos` `X de 6`, `Valor cadastrado`) à direita | 3 colunas (`lg:grid-cols-3`): `Gratuito`, `Pro`, `Enterprise`; card atual com borda `--brand-primary`, fundo suave `--brand-soft-bg`, tag `Plano atual` e botão desabilitado `✓ Plano atual` | `<table>` semântica 4 colunas (`RECURSO`, `Gratuito`, `Pro [Atual]`, `Enterprise`), coluna atual com tint sutil, tags `Em breve` e legenda inferior | Lista horizontal: `De → Para` + data/hora + sub-nota âmbar condicional à esquerda; badge `Você` / `Administrador` à direita |
| **Tablet (`1024px`, `lg:`)** | Sidebar lateral visível com **Planos** ativo | Cabeçalho em cima + faixa interna de 3 colunas de metadados abaixo | 3 colunas (`lg:grid-cols-3`) | `<table>` semântica 4 colunas completa | Lista horizontal (mesmo padrão desktop) |
| **Tablet (`768px`, `md:`)** | Sidebar lateral visível com **Planos** ativo | Cabeçalho em cima + faixa interna de 3 colunas de metadados abaixo | **1 coluna de cards horizontais** (`grid-cols-1 lg:grid-cols-3`): título/descrição à esquerda, preço + botão à direita, chips de recursos em wrap na base | `<table>` semântica 4 colunas completa | Itens empilhados (badge `Você` / `Administrador` abaixo da data) |
| **Mobile (`390px` / min `360px`, `< 768px`)** | Header mobile (tema + menu conta); **Bottom Nav SEM item Planos** | Cabeçalho empilhado + faixa 3 colunas compactas abaixo | **1 coluna empilhada com plano atual primeiro** (`order-first md:order-none`), CTAs `h-11` full-width | **Cards por recurso** (`md:hidden`): 1 bloco por recurso com 3 pílulas (`Gratuito`, `Pro`, `Enterp.`) + `sr-only` *"Incluso"/"Não incluso"*, zero scroll horizontal | Itens empilhados em 1 coluna |

**Estados obrigatórios da Tela de Planos (`04`):**
- **Plano atual padrão:** badge verde `Ativo`.
- **Plano atual com `custom_features`:** badge `Ativo` + badge âmbar `Personalizado` + faixa de alerta amarela (*"Personalizado pelo administrador — Seus recursos individuais prevalecem sobre o plano. Ao trocar de plano, eles voltam ao padrão do novo plano."*).
- **Plano atual fora da grade pública (`!plan.active?`, ex.: Cortesia):** badge `Ativo` + badge neutro `Fora da grade pública` + metadado `Recursos: Definidos pelo admin` + faixa informativa (*"Este plano não está disponível para autoatendimento..."*).
- **Histórico vazio:** ícone de relógio + *"Nenhuma troca de plano registrada ainda."* + texto explicativo.
- **Toasts (`#flash_messages`, `aria-live="polite"`):** sucesso (*"Plano alterado — Seu plano agora é X. Nenhuma cobrança foi feita."*) e mesmo plano (*"Nada mudou — Você já está no plano X."*).

### 4.2 Drawer / Bottom Sheet de Revisão (`GET /plans/:key/review` — Protótipos `02`, `03`, `04`, `11`, `15`)

| Breakpoint | Container | Estrutura e Comportamento |
| :--- | :--- | :--- |
| **Desktop (`1440px`) & Tablet (`768px`, `1024px`)** | Floating Sheet à direita (`sm:w-[456px]`, `sm:rounded-[24px]`, `shared/ui/drawer`) | Cabeçalho `Revisar troca de plano` + `×`; cards lado a lado `Plano atual → Novo plano`; lista `O QUE MUDA` (`+` verde em upgrade, `−` vermelho em downgrade, tag `Em breve`); caixa azul suave **`Sem cobrança agora`**; caixa amarela condicional **`Suas personalizações serão removidas`**; caixa verde condicional **`Seus dados continuam seguros`** (downgrade); rodapé `Cancelar` + `Confirmar troca`. |
| **Mobile (`390px`, `< 640px`)** | Bottom Sheet (`rounded-t-[28px]`, handle superior, `max-h-[92dvh]`) | Mesmo conteúdo com scroll interno no corpo e rodapé fixo com 2 botões `h-11` lado a lado (`Cancelar` + `Confirmar troca`). |

**Estados obrigatórios do Drawer (`04`):**
- **Upgrade / Downgrade simples** (com ou sem `custom_features`).
- **Enviando:** botões travados (`data-turbo-submits-with`, rótulo *"Aplicando troca..."* com spinner).
- **Erro de concorrência (`422`):** alerta vermelho inline no topo (`role="alert"`: *"O plano mudou enquanto você revisava..."*), mantendo o Drawer aberto com o novo plano atual e delta recalculado.
- **Fechamento por `Escape` / `Cancelar` / backdrop:** nenhuma mutação e foco retornado ao botão acionador.

### 4.3 Pontos de Acesso (`05`, `10`)
- **Sidebar desktop (`_sidebar.html.erb`):** item `Planos` (ícone camadas) entre `Recorrências` e `Painel Admin`.
- **Menu da conta mobile (`_header_account_menu.html.erb` variante `:compact`):** exibe nome + `plan_badge` no cabeçalho do popover e item **`Planos`** em 1º lugar (com chevron `›` e destaque quando ativo), acima de `Editar Perfil`, `Idioma` e `Sair`.
- **Modal `Editar Perfil` (`profiles/_form.html.erb`):** bloco `PLANO ATUAL` exibe badge `Ativo` e botão pílula full-width **`Alterar plano →`** (`data: { turbo_frame: "_top" }`).

### 4.4 Admin: Lista (`/admin/users`) e Detalhe (`/admin/users/:id`) — Protótipos `06`, `07`, `08`, `12`, `16`

| Tela / Breakpoint | Layout e Comportamento |
| :--- | :--- |
| **`/admin/users` (`1440px`, `768px`, `390px`)** | Acima da tabela, adiciona barra segmentada **Plano:** `Todos os planos \| Gratuito \| Pro \| Enterprise` preservando `q` e `role`. Na coluna `PLANO`, exibe `plan_badge(user.plan)` + badge âmbar `Personalizado` abaixo quando `custom_features_override?`. |
| **`/admin/users/:id` — Desktop (`1440px`)** | Card **"Plano e recursos"**: 3 radio cards em 3 colunas (`lg:grid-cols-3`) marcando `Atual` e `Novo plano`; painel **"Prévia de impacto"** com 2 colunas internas (`DEIXA DE TER`/`PASSA A TER` à esquerda | `USO ATUAL` movimentações + recorrências ativas + *"Nada é apagado na troca."* à direita) e alerta amarelo condicional *"As personalizações serão removidas"*; textarea `Motivo da troca (obrigatório)`; rodapé com disclosure *"Personalizar recursos individuais"* à esquerda e `Cancelar` + `Confirmar alteração` à direita. Abaixo, card **"Histórico de alterações de plano"** em lista horizontal. |
| **`/admin/users/:id` — Tablet (`768px`) & Mobile (`390px`)** | Radio cards empilhados em **1 coluna** (`grid-cols-1 lg:grid-cols-3`); Prévia de impacto em 1 coluna com os 2 boxes de uso lado a lado; disclosure *"Personalizar recursos individuais"* centralizado acima dos botões **full-width empilhados** (`Confirmar alteração` acima de `Cancelar`); Histórico com badge `Admin`/`Self-service` empilhado abaixo de `De → Para`. |
| **Estado de erro `422` (`08`)** | Banner vermelho no topo do card (*"Não foi possível alterar o plano — Preencha o motivo da troca. Suas outras escolhas foram mantidas."*) + borda vermelha e mensagem inline no textarea (`role="alert"`), preservando o plano selecionado e a prévia de impacto. |

---

## 5. Plano de Fatiamento em PRs Independentes

- **Regra de contagem:** apenas arquivos de código de produção (`.rb` incluindo migrations e `schema.rb`, `.erb`, `.js`, `.css`). Exclui `spec/`, `config/locales/`, `docs/`.
- **Topologia:** **3 PRs em 2 ondas rasas** (sem empilhamento longo; **PR-2 e PR-3 têm ZERO arquivos de produção em comum** e podem rodar em paralelo sobre `master` assim que o PR-1 entrar).
- **Média de arquivos de produção:** `(13 + 15 + 9) / 3` = **12,3 arquivos de produção/PR** (PR-3 sobe de 6 para 9 arquivos ao absorver a reconciliação da `PEND-01`, mantendo PR-3 abaixo de 10 arquivos e 0 sobreposição com PR-2).

| Ordem | Onda | PR / Branch sugerida | Base | Dependência | Prod (est.) | Escopo principal | Validação obrigatória |
| :---: | :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| 1 | Onda 0 | **PR-1** `feat/billing-foundation-manual-gateway` | `master` | Nenhuma | **13** | Migrations + backfill, `Subscription`, `PlanChangeLog`, `Billing::Gateway`, `ManualGateway`, `PlanDiff`, `ChangePlanService`, `plan_badge` semântico | `rspec`, `rubocop`, `brakeman`, `db:migrate` + rollback |
| 2 | Onda 1 | **PR-2** `feat/plans-self-service-ui` | `master` | PR-1 | **15** | Tela `/plans`, Drawer/Bottom Sheet de revisão, `PATCH /subscription`, histórico da conta, Sidebar, menu mobile e modal Perfil (`US-01`, `US-02`, `US-04` usuário) | `rspec` (request + system/view), `rubocop`, `brakeman`, `tailwindcss:build` |
| 2 | Onda 1 | **PR-3** `feat/admin-plan-change-impact-history` | `master` | PR-1 | **9** | `/admin/users` (filtro por plano + `Personalizado`), `/admin/users/:id` (prévia de impacto, motivo obrigatório `422`, `ChangePlanService` e histórico auditável) e reconciliação da `PEND-01` (`US-03`, `US-04` admin) | `rspec` (request + system + reconciliação), `rubocop`, `brakeman`, `db:migrate` + rollback, `tailwindcss:build` |

### Spec por Fatia

#### PR-1 — Fundação de Billing, Assinaturas, Histórico e `ManualGateway` (Backend)
- **Escopo:** evoluir `plans` (`active`, `sort_order`, `limits`), criar `subscriptions` (com índice parcial único de assinatura ativa e backfill das contas atuais como `active` / `manual`) e `plan_change_logs` (*append-only*), implementar `Billing::Result`, `Billing::Gateway`, `Billing::Gateways::ManualGateway`, `Billing::PlanDiff` e `Billing::ChangePlanService` (com `user.with_lock`, limpeza atômica de `custom_features`, detecção de conflito/no-op e telemetria) e migrar `ApplicationHelper#plan_badge` para tokens semânticos.
- **Critérios de aceite:** fundação técnica das `US-02`, `US-03` e `US-04` (invariante de assinatura única ativa no PostgreSQL, backfill sem perda, imutabilidade de logs, limpeza de `custom_features`, concorrência via lock, contraste AA no `plan_badge`).
- **Estados e breakpoints:** N/A (apenas ajuste de tokens em `plan_badge`, validado em Light/Dark sem regressão visual).
- **Arquivos de produção previstos (13):**
  1. `db/migrate/<timestamp>_create_billing_subscriptions_and_plan_change_logs.rb`
  2. `db/schema.rb`
  3. `db/seeds.rb`
  4. `app/models/plan.rb`
  5. `app/models/user.rb`
  6. `app/models/subscription.rb`
  7. `app/models/plan_change_log.rb`
  8. `app/services/billing/result.rb`
  9. `app/services/billing/gateway.rb`
  10. `app/services/billing/gateways/manual_gateway.rb`
  11. `app/services/billing/plan_diff.rb`
  12. `app/services/billing/change_plan_service.rb`
  13. `app/helpers/application_helper.rb`
- **Fora de escopo:** rotas/views de `/plans`, alterações em `Admin::UsersController`, gateways pagos, enforcement de `can_use_feature?`.

#### PR-2 — Tela de Planos Self-Service, Drawer de Revisão, Navegação e Histórico do Usuário (Backend + Frontend)
- **Escopo:** rotas `GET /plans`, `GET /plans/:key/review` e `PATCH /subscription`, `PlansController`, `SubscriptionsController`, `PlansHelper`, página completa de planos com card resumo (padrão / `Personalizado` / `Fora da grade pública`), grade dos 3 planos, matriz comparativa acessível (tabela desktop/tablet + cards mobile), histórico próprio com estado vazio, Drawer/Bottom Sheet de revisão reutilizando `shared/ui/drawer` (incluindo envio travado, conflito `422`, alertas condicionais e toasts) e pontos de entrada na Sidebar, menu da conta mobile e modal `Editar Perfil`.
- **Critérios de aceite:** todos os critérios da **`US-01`**, **`US-02`** e parte do usuário da **`US-04`** em `planos-historias.md`, com traduções completas em `config/locales/pt-BR.yml` e `config/locales/en.yml`.
- **Estados e breakpoints:** Seções **4.1**, **4.2** e **4.3** deste spec (`360px`/`390px`, `768px`, `1024px`, `1440px`, Light & Dark; protótipos `01`–`05`, `09`–`11`, `13`–`15`).
- **Arquivos de produção previstos (15):**
  1. `config/routes.rb`
  2. `app/controllers/plans_controller.rb`
  3. `app/controllers/subscriptions_controller.rb`
  4. `app/helpers/plans_helper.rb`
  5. `app/views/plans/index.html.erb`
  6. `app/views/plans/_current_plan_card.html.erb`
  7. `app/views/plans/_plan_cards.html.erb`
  8. `app/views/plans/_comparison_table.html.erb`
  9. `app/views/plans/_history.html.erb`
  10. `app/views/plans/review.html.erb`
  11. `app/views/plans/_review_drawer.html.erb`
  12. `app/views/subscriptions/update.turbo_stream.erb`
  13. `app/views/shared/_sidebar.html.erb`
  14. `app/views/shared/_header_account_menu.html.erb`
  15. `app/views/profiles/_form.html.erb`
- **Fora de escopo:** `_bottom_nav.html.erb` (não adicionar Planos), área `/admin/*`, cobrança/checkout, toggle mensal/anual, trial, bloqueio de recursos.

#### PR-3 — Admin: Filtro por Plano, Prévia de Impacto, Motivo Obrigatório, Histórico Auditável e Reconciliação (`PEND-01`) (Backend + Frontend)
- **Escopo:** adicionar filtro por plano (`params[:plan]`) e badge `Personalizado` em `/admin/users`; evoluir `/admin/users/:id` para usar `Billing::ChangePlanService` em toda troca de plano (eliminando atualização direta de `users.plan_id`) com **Prévia de Impacto** dinâmica (`plan_override_controller.js` exibindo delta `+`/`−`, uso atual e alerta de remoção de `custom_features`), campo **Motivo** obrigatório com tratamento de erro `422` preservando seleções, disclosure *"Personalizar recursos individuais"* para overrides no mesmo plano e seção **"Histórico de alterações de plano"** (`US-04` admin).
- **Pendência obrigatória de QA (`PEND-01` em `docs/qa-report.md`):**
  1. **Troca via serviço no Admin:** garantir que `Admin::UsersController#update` delegue toda troca de plano a `Billing::ChangePlanService`, atualizando `subscriptions.plan_id`, `users.plan_id` e gravando `plan_change_logs` na mesma transação.
  2. **Reconciliação de dados divergentes (migration idempotente):** adicionar migration de dados que identifique usuários cuja assinatura ativa esteja divergente de `users.plan_id` (`subscriptions.plan_id != users.plan_id`) devido à janela entre PR-1 e PR-3, atualize `subscriptions.plan_id` para o plano vigente em `users.plan_id` e registre uma entrada *append-only* em `plan_change_logs` (`source: "system"`, `reason: "Reconciliação automática de divergência entre usuário e assinatura (PEND-01)"`, `metadata: { reconciled: true, reference: "PEND-01" }`).
  3. **Salvaguarda no `Billing::ChangePlanService`:** dentro de `user.with_lock`, antes de retornar `:noop` quando `user.plan_id == target_plan.id`, verificar se `active_subscription` está ausente ou com `plan_id != user.plan_id`; se divergir, reconciliar a assinatura (atualizando `plan_id` para `target_plan.id` e registrando `PlanChangeLog` `source: "system"` de reconciliação) para nunca deixar estado divergente sem correção.
- **Critérios de aceite:** todos os critérios da **`US-03`**, parte administrativa da **`US-04`** em `planos-historias.md` e fechamento integral da **`PEND-01`** (`docs/qa-report.md`): nenhuma troca pelo Admin gera divergência entre `users.plan_id` e `subscriptions.plan_id`, contas já divergentes são reconciliadas pela migration de forma idempotente e o serviço não retorna `:noop` silencioso diante de assinatura desalinhada; inclui HTTP `404` para não-admins, estética neutra grafite sem roxo e `PT-BR`/`EN`.
- **Estados e breakpoints:** Seção **4.4** deste spec (`360px`/`390px`, `768px`, `1440px`, Light & Dark; protótipos `06`–`08`, `12`, `16`).
- **Arquivos de produção previstos (9):**
  1. `db/migrate/<timestamp>_reconcile_divergent_user_subscriptions.rb`
  2. `db/schema.rb`
  3. `app/services/billing/change_plan_service.rb`
  4. `app/controllers/admin/users_controller.rb`
  5. `app/views/admin/users/index.html.erb`
  6. `app/views/admin/users/show.html.erb`
  7. `app/views/admin/users/_plan_management.html.erb`
  8. `app/views/admin/users/_plan_history.html.erb`
  9. `app/javascript/controllers/plan_override_controller.js`
- **Fora de escopo:** criação/edição de planos pelo Admin, rotas novas em `config/routes.rb`, alterações na tela self-service `/plans`.

---

## 6. Pré-requisitos de Infra / DevOps

- **Nenhum ajuste prévio de infra ou CI é necessário antes do PR-1.**
- Não introduz novas gems, novos serviços Docker nem variáveis obrigatórias de ambiente (`BILLING_PROVIDER` tem default `"manual"`).
- **Atenção operacional:**
  - Não alterar nem reiniciar o contêiner em execução na porta `3002` fora do fluxo apropriado.
  - Ao abrir branches de cada PR a partir de `master`, manter working tree limpo (não incluir arquivos não rastreados pré-existentes de outros épicos).
  - Atualizar `docs/api-contract.md` nos PRs que adicionarem ou alterarem contratos HTTP/Turbo (`PR-2` e `PR-3`).
