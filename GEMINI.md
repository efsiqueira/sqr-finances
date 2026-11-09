# Sqr Finance — Diretrizes de Engenharia e Regras de Desenvolvimento

Este arquivo define os padrões mandatórios de arquitetura, codificação, segurança e testes do **Sqr Finance**. Todas as implementações e agentes atuando no projeto devem seguir estritamente estas diretrizes.

---

## 1. Stack Tecnológica e Versões

* **Linguagem:** Ruby 3.3+
* **Framework Web:** Ruby on Rails 8.0 (Monólito Modular Web / Server-Driven UI)
* **Frontend Reativo:** Hotwire (*Turbo Drive, Turbo Frames, Turbo Streams* e *Stimulus JS*) — sem SPAs desacopladas
* **Banco de Dados:** PostgreSQL 16 (ACID, precisão `NUMERIC(12,2)`)
* **Processamento Assíncrono:** Redis 7 + Sidekiq 7 (com agendamentos via Sidekiq Cron)
* **Autenticação:** Baseada em sessão com `bcrypt` (`has_secure_password`), escopada via `Current.user`
* **Testes & Qualidade:** RSpec, FactoryBot e RuboCop (`rubocop-rails-omakase`)

---

## 2. Princípios Arquiteturais Obrigatórios

### 2.1 Multi-Tenancy Lógico Estrito e Indistinguibilidade 404 (ADR-008)
* **Sempre escopar queries pelo usuário logado:** Todas as operações de leitura, atualização ou exclusão de dados devem ser encadeadas a partir de `Current.user` (ex: `Current.user.transactions.find(...)`).
* **Proibido buscar registros diretamente pelo model:** Nunca faça `Transaction.find(params[:id])` ou `Recurrence.find(params[:id])`.
* **Segurança contra enumeração:** Tentativas de acesso a recursos pertencentes a outros usuários devem invariavelmente resultar em `ActiveRecord::RecordNotFound` (`HTTP 404 Not Found`), jamais expondo `403 Forbidden` ou mensagens que indiquem a existência do registro.

### 2.2 Controllers Magros e Services de Domínio Puros (ADR-011)
* **Controllers Enxutos:** Controllers limitam-se a autenticar, validar parâmetros de entrada, delegar operações para models simples ou services de domínio, e renderizar views/Turbo Streams.
* **Services de Domínio:** Regras de negócio complexas, cálculos e agregações residem em `app/services/`:
  * `FinancialAggregationService`: Pushdown SQL para cálculo de saldos e agregações.
  * `RecurrenceProcessorService`: Identificação de ciclos de recorrência pendentes.
  * `RecurrenceExecutionService`: Criação atômica e idempotente da transação efetiva.
* **DTOs Imutáveis:** Services que retornam estruturas de agregação devem utilizar `Data.define` para objetos de valor imutáveis.

### 2.3 Cálculo Dinâmico de Saldos — Zero Saldo Estático (ADR-001)
* Nunca armazene o saldo do usuário como coluna estática na tabela `users`.
* O saldo histórico e as métricas do período devem ser calculados dinamicamente via queries SQL otimizadas (`SUM(CASE WHEN transaction_type = 'income' ...)`), apoiadas em índices compostos `(user_id, occurred_at DESC)`.

### 2.4 Idempotência no Banco e Preservação de Histórico (ADR-002, ADR-004)
* A idempotência da geração de transações recorrentes é garantida no nível do PostgreSQL pela chave única composta em `recurrence_executions (recurrence_id, scheduled_for)`.
* Tratamento de concorrência: `ActiveRecord::RecordNotUnique` deve ser capturado silenciosamente nos workers de background, tratando duplicatas como sucesso idempotente.
* **Soft-delete em regras de recorrência:** Exclusão de recorrências utiliza exclusão lógica (`active = false`, `deleted_at = NOW()`).
* **Auditoria:** `recurrence_executions.recurrence_id` possui `ON DELETE RESTRICT`, impedindo a destruição física do histórico de auditoria.

### 2.5 Modelo Monetário Positivo e Fatos Materiais (ADR-009)
* O valor de qualquer transação é estritamente positivo (`amount > 0`) com precisão monetária `NUMERIC(12,2)`.
* O tipo é discreto: `income` ou `expense`.
* Paridade de constraints:
  * `income`: `payment_method` deve ser estritamente `NULL`.
  * `expense`: `payment_method` é obrigatório (`pix`, `debit`, `boleto`, `cash`).

### 2.6 Interface Orientada a Servidor (Hotwire) (ADR-003)
* Respostas a mutações (criação, edição, exclusão de transações) utilizam Turbo Streams para atualizar partes específicas da página sem full-page reloads.
* Fragmentos independentes usam Turbo Frames (ex: `dashboard_metrics`, `transactions_list`).
* Stimulus é reservado estritamente para comportamentos cosméticos no cliente (máscaras de moeda, toggles de modal, fechamento de toasts).

---

## 3. Padrões de Código e Diretrizes de Implementação

* **Ruby Style:** Siga as convenções do Rails 8 Omakase (`bundle exec rubocop`).
* **Sem Código Morto:** Não deixe blocos comentados, métodos não utilizados ou TODOs em código mesclado.
* **Migrations de Banco:**
  * Sempre declare constraints no banco (`NOT NULL`, `CHECK`, chaves estrangeiras com ação explícita e índices únicos).
  * Chaves e índices devem refletir exatamente as regras de negócio documentadas nas especificações técnicas (`docs/tech-specs/`).
* **Workers de Background (Sidekiq):**
  * Jobs devem ser idempotentes e atômicos.
  * Passar apenas identificadores primitivos (`id`, `scheduled_for`) como argumentos do job.

---

## 4. Estratégia de Testes (RSpec)

* **Models:** Validar validações de schema, constraints de integridade, scopes de tenant e métodos de negócio.
* **Services:** Cobrir amplamente cenários de sucesso, cenários de erro, idempotência e cálculos de limites de datas.
* **Requests / Controllers:** Garantir que acessos com IDs inválidos ou de outros tenants retornem `404 Not Found`. Testar respostas HTML e Turbo Stream.
* **Factories:** Criar factories válidas com FactoryBot sem bypass de validações.

---

## 5. Fluxo de Trabalho de Desenvolvimento

O ciclo de vida de qualquer demanda neste projeto segue o fluxo de engenharia:
0. **Spike (`sqr-spike` — quando aplicável):** Estudo preliminar de viabilidade e Prova de Conceito (PoC) com timebox definido para mitigar incertezas técnicas, comparar bibliotecas/alternativas e gerar evidências empíricas antes de iniciar a especificação formal.
1. **Spec (`sqr-spec`):** Entrevista de levantamento de requisitos, edge cases, contratos de teste e geração do `.md` de especificação em `docs/tech-specs/tasks/`.
2. **Plan (`sqr-plan`):** Decomposição da especificação aprovada em passos atômicos ordenados por camadas (Postgres, Domínio, Hotwire, Sidekiq), guiado por TDD.
3. **Execution:** Codificação com TDD (testes primeiro ou paralelos), respeitando o isolamento arquitetural e executando validações contínuas (`bundle exec rspec` e `bundle exec rubocop`).
4. **Review Dual em Paralelo (`sqr-code-review`):**
   * Disparo de dois subagentes especializados em paralelo sobre o contexto e `git diff`:
     * **Subagente 1 (Arquiteto & Conformidade):** Inspeciona multi-tenancy (`Current.user`), controllers magros, pure services, integridade no Postgres e estilo Omakase.
     * **Subagente 2 (Bug Hunter & Edge Cases):** Caça a potenciais bugs, falhas silenciosas, regressões, condições de corrida e cenários de borda não cobertos.
5. **Delivery / PR:** Após a aprovação consensual do review (e correções, se necessárias):
   * Realização dos commits semânticos e `git push origin <branch>`.
   * Geração e abertura da Pull Request via `gh pr create` utilizando estritamente o template oficial em `.github/pull_request_template.md`.
