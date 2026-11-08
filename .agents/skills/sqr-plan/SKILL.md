---
name: sqr-plan
description: >-
  Atua como a segunda etapa do fluxo de desenvolvimento (spec -> plan -> execution).
  Consome o arquivo de especificação técnica gerado pelo sqr-spec e decompõe a demanda
  em um plano de implementação atômico, ordenado por camadas (Postgres, Domínio,
  Hotwire, Sidekiq), guiado por TDD e alinhado às diretrizes de GEMINI.md.
---

# Sqr Finance — Skill de Planejamento de Implementação (`sqr-plan`)

Esta skill é a ponte entre a **especificação** aprovada e a **execução** no ciclo:
$$\text{spec} \longrightarrow \text{plan} \longrightarrow \text{execution}$$

Ela consome o documento de especificação técnica (gerado pela skill `sqr-spec` em `docs/tech-specs/tasks/TS-T<ID>-<slug>.md`) e o traduz em um plano de engenharia granular, atômico e verificável.

---

## Procedimento de Execução

### Etapa 1: Carregar e Validar a Especificação
1. Identifique o arquivo de especificação técnica alvo em [docs/tech-specs/tasks/](../../../docs/tech-specs/tasks/).
2. Verifique se o documento possui:
   * Critérios de aceite claros.
   * Regras de isolamento de tenant e validações.
   * Edge cases e escopo negativo.
   * Requisitos de arquitetura (ADRs, migrations, diagramas).
   * Matriz de skills e pós-implementação.

### Etapa 2: Decompor em Fases e Tarefas Atômicas
Siga o roteiro em [Diretrizes de Planejamento](./references/planning-guidelines.md) e o template em [Plano de Implementação](./resources/templates/implementation-plan.md):

1. **Fase 1: Persistência & Schemas (PostgreSQL)**
   * Migrations com constraints rígidas (`NOT NULL`, `CHECK`, FKs com `ON DELETE`).
   * Índices compostos voltados a queries com `user_id`.
   * Comando de validação: `bin/rails db:migrate`.
2. **Fase 2: Domínio & Regras de Negócio (TDD / RSpec)**
   * Testes de model e integridade de tenant via `Current.user`.
   * Services puros e sem estado, retornando DTOs imutáveis (`Data.define`).
   * Comando de validação: `bundle exec rspec spec/...`.
3. **Fase 3: Camada Web & Interface Reativa (Hotwire)**
   * Rotas e Controllers enxutos com retorno estrito de `404 Not Found` para cross-tenant.
   * Turbo Frames e Turbo Streams para reatividade sem SPA.
   * Stimulus apenas para comportamentos cosméticos de cliente.
4. **Fase 4: Processamento em Background (Sidekiq - quando aplicável)**
   * Workers idempotentes tratando concorrência e argumentos primitivos.
5. **Fase 5: Gate de Qualidade & Pós-Implementação**
   * Rodar suíte completa: `bundle exec rspec`.
   * Checagem de estilo e boas práticas: `bundle exec rubocop`.
   * Revisão de código com a skill `sqr-code-review`.
   * Atualização de ADR ou diagramas Mermaid caso sinalizado na especificação.

### Etapa 3: Apresentar o Plano e Obter Aprovação do Usuário
1. Apresente o plano detalhado ao usuário ou crie um artifact estruturado com o checklist de execução.
2. Destaque:
   * A ordem das tarefas.
   * Os arquivos que serão criados ou editados.
   * Os comandos de teste que validarão cada etapa.
3. Aguarde o consentimento do usuário para iniciar a fase de **Execução (`execution`)**.
