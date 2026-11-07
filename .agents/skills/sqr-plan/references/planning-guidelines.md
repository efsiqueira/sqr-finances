# Diretrizes de Planejamento Técnico (`sqr-plan`)

Este guia orienta o agente na construção de planos de implementação atômicos, seguros e alinhados às diretrizes do projeto (`GEMINI.md`).

---

## 1. Princípios do Planejamento no Sqr Finance

1. **Ordenação Bottom-Up (Camadas):**
   * Sempre planeje primeiro a fundação de dados (Banco de Dados/Postgres), depois o domínio (Models/Services), em seguida a camada Web/Hotwire, e por fim o processamento assíncrono (Sidekiq).
2. **Atomicidade e Rastreabilidade:**
   * Cada tarefa do plano deve alterar um escopo coeso de arquivos e possuir um **comando de validação imediato** (ex: um comando de RSpec específico para aquela classe).
3. **TDD (Test-Driven Development):**
   * O teste (unitário ou de request) deve ser planejado juntamente ou antes da implementação da regra correspondente.
4. **Verificação de Segurança & Tenant Isolation:**
   * Todo plano que envolve controller ou query precisa incluir explicitamente a validação de que recursos pertencentes a outros usuários retornam `404 Not Found`.

---

## 2. Checklists de Validação por Camada

### Camada 1: Banco de Dados / Migrations
- A migration possui constraints `NOT NULL` onde obrigatório?
- Existem constraints `CHECK` e chaves estrangeiras com ação explícita (`ON DELETE RESTRICT` / `ON DELETE CASCADE`)?
- Há índices para queries filtradas por `user_id` e ordenadas por data?

### Camada 2: Domínio e Services
- A regra de negócio está encapsulada em um Service ou Model, e não no Controller?
- O Service retorna objetos de valor imutáveis (`Data.define`)?
- As operações que alteram múltiplos registros utilizam transações ACID (`ActiveRecord::Base.transaction`)?

### Camada 3: Web / Hotwire
- O Controller está magro, apenas instanciando o Service ou delegando para `Current.user`?
- As atualizações de interface utilizam Turbo Streams para cirurgia no DOM sem full-page reload?
- O JavaScript Stimulus é restrito a comportamentos visuais do cliente (máscaras, modals)?

### Camada 4: Background Workers
- Os parâmetros enviados ao Sidekiq são primitivos (`id`, `string`, `integer`)?
- O worker é idempotente e captura `ActiveRecord::RecordNotUnique` silenciosamente?
