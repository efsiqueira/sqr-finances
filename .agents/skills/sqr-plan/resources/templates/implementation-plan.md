# Template: Implementation Plan

- **Referência da Especificação:** `docs/tech-specs/tasks/TS-T<NUMERO>-<SLUG>.md`
- **Tipo:** Feature | Bugfix | Refactor
- **Status do Plano:** Pronto para Execução
- **Estratégia:** TDD (Test-Driven Development) & Camadas Incrementais

---

## 1. Visão Geral da Decomposição
<!-- Resumo sucinto do fluxo de entrega e ordem de execução dos componentes -->
* **Camada de Dados / Persistência:** (Migrations, Constraints, Índices)
* **Camada de Domínio:** (Models, Scopes, Services, DTOs imutáveis)
* **Camada Web / Hotwire:** (Controllers enxutos, Turbo Frames, Turbo Streams, Views)
* **Processamento Assíncrono:** (Sidekiq Workers, Jobs idempotentes - se aplicável)

---

## 2. Tarefas Atômicas de Implementação

<!-- Cada tarefa deve ter escopo isolado, arquivos afetados e comando de validação -->

### Fase 1: Persistência & Schemas (PostgreSQL)
- [ ] **Tarefa 1.1: Migration e Constraints de Banco**
  * **Arquivos:** `db/migrate/<timestamp>_...rb`
  * **Regras:** Declarar `NOT NULL`, constraints `CHECK`, chaves estrangeiras com ação explícita e índices compostos.
  * **Validação:** `bin/rails db:migrate && bin/rails db:test:prepare`

---

### Fase 2: Domínio & Regras de Negócio (TDD com RSpec)
- [ ] **Tarefa 2.1: Model & Validações de Tenant**
  * **Arquivos:** `app/models/...rb`, `spec/models/..._spec.rb`, `spec/factories/...rb`
  * **Regras:** Validação de constraints, escopo estrito via `Current.user`.
  * **Validação:** `bundle exec rspec spec/models/..._spec.rb`

- [ ] **Tarefa 2.2: Services de Domínio (se aplicável)**
  * **Arquivos:** `app/services/...rb`, `spec/services/..._spec.rb`
  * **Regras:** Services puros e sem estado, DTOs via `Data.define`, queries SQL pushdown.
  * **Validação:** `bundle exec rspec spec/services/..._spec.rb`

---

### Fase 3: Camada Web & Interface Reativa (Hotwire)
- [ ] **Tarefa 3.1: Controller & Rotas**
  * **Arquivos:** `config/routes.rb`, `app/controllers/...rb`, `spec/requests/..._spec.rb`
  * **Regras:** Controller magro, buscar somente através de `Current.user`, garantir `404 Not Found` em acessos cruzados.
  * **Validação:** `bundle exec rspec spec/requests/..._spec.rb`

- [ ] **Tarefa 3.2: Views, Turbo Frames & Turbo Streams**
  * **Arquivos:** `app/views/...`, `app/javascript/controllers/...`
  * **Regras:** Atualizações parciais de tela sem full-page reload, Stimulus apenas para comportamentos cosméticos no cliente.
  * **Validação:** Testes de sistema/request e checagem visual.

---

### Fase 4: Processamento em Background (Sidekiq - se aplicável)
- [ ] **Tarefa 4.1: Workers Idempotentes**
  * **Arquivos:** `app/workers/...rb` ou `app/sidekiq/...rb`, `spec/workers/..._spec.rb`
  * **Regras:** Argumentos primitivos (`id`, `date`), captura graciosa de `ActiveRecord::RecordNotUnique`.
  * **Validação:** `bundle exec rspec spec/workers/..._spec.rb`

---

### Fase 5: Gate de Qualidade & Pós-Implementação
- [ ] **Tarefa 5.1: Execução Completa da Suíte de Testes**
  * **Comando:** `bundle exec rspec`
- [ ] **Tarefa 5.2: Análise Estática de Estilo & Boas Práticas**
  * **Comando:** `bundle exec rubocop`
- [ ] **Tarefa 5.3: Revisão Automatizada de Código**
  * **Ação:** Invocar skill `sqr-code-review`
- [ ] **Tarefa 5.4: Documentação Adicional**
  * **Ação:** Gerar ADR ou atualizar diagrama Mermaid caso exigido na especificação.

---

## 3. Matriz de Subagents & Orquestração
* **Tarefas passíveis de delegação a Subagents:**
  - Pesquisa/investigação pontual -> Subagent `research`
  - Geração de diagramas -> Subagent / comando de diagramas Mermaid
