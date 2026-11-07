# Template: Feature Specification

- **ID da Tarefa:** `TS-T<NUMERO>-<SLUG>`
- **Tipo:** Feature (Nova Funcionalidade)
- **Status:** Especificado (Aguardando Planejamento)
- **Data de Criação:** `<YYYY-MM-DD>`
- **Autor/Demandante:** Engenharia Sqr Finance

---

## 1. Contexto & Objetivo
<!-- Descreva qual problema de negócio essa feature resolve e qual valor ela entrega para o usuário. -->
### 1.1 O que será construído
...

### 1.2 Motivação / Dor do Usuário
...

---

## 2. Critérios de Aceite (Acceptance Criteria)
<!-- Liste em formato de checklist ou cenários Gherkin objetivos e mensuráveis. -->
- [ ] **CA-01:** Dado que ..., quando ..., então ...
- [ ] **CA-02:** ...

---

## 3. Regras de Negócio e Validações
* **Isolamento de Tenant:** Todas as operações devem ser escopadas rigorosamente por `Current.user`.
* **Regras de Domínio:**
  * Regra 1: ...
  * Regra 2: ...

---

## 4. Edge Cases e Escopo Negativo
### 4.1 Edge Cases (Cenários de Borda / Exceções)
* [ ] O que ocorre em caso de requisições concorrentes ou dados nulos/inválidos?
* [ ] Comportamento quando o registro não existir ou pertencer a outro usuário (retornar 404).

### 4.2 Escopo Negativo (O que NÃO será feito nesta tarefa)
* [ ] Não contempla ...
* [ ] Não altera ...

---

## 5. Estratégia de Testes
<!-- Quais testes no RSpec devem ser implementados para garantir a cobertura. -->
* **Unitários (Models/Services):**
  - [ ] Model: validações e scopes
  - [ ] Service: casos nominais e cenários de erro
* **Integração / Request (Controllers):**
  - [ ] Resposta com sucesso (HTML / Turbo Stream)
  - [ ] Tentativa de acesso sem autenticação (redirecionamento)
  - [ ] Tentativa de acesso cruzado entre tenants (404 Not Found)
* **System / E2E:**
  - [ ] Interação na UI com Hotwire/Turbo

---

## 6. Decisões Arquiteturais & Documentação
- [ ] **Requer nova ADR?** (Sim/Não) — Se sim, tema sugerido: `...`
- [ ] **Requer atualização de diagrama C4 / Mermaid?** (Sim/Não)
- [ ] **Requer migration no PostgreSQL?** (Sim/Não) — Se sim, detalhar constraints (`NOT NULL`, `CHECK`, chaves estrangeiras).

---

## 7. Matriz de Skills & Orquestração de Agentes

### 7.1 Skills a Aplicar Durante a Implementação:
- `GEMINI.md` (Padrões mandatórios de arquitetura e codificação)
- `sqr-code-guidelines` (se aplicável)
- `sqr-architecture-guidelines` (se aplicável)

### 7.2 Subagents a Invocar:
- `research` (caso haja dependência ou API externa a analisar)
- Execução isolada em subagent (se a tarefa for desacoplada)

### 7.3 Skills & Ações Pós-Implementação (Gate de Qualidade):
- Execução da suíte de testes: `bundle exec rspec`
- Validação de lint e estilo: `bundle exec rubocop`
- `sqr-code-review` (Revisão estática de segurança e conformidade)

---

## 8. Hand-off para Planejamento
- [ ] Especificação validada e aprovada pelo demandante.
- [ ] Próximo passo: Executar fase de **Planejamento (`plan`)** para quebrar a especificação em tarefas atômicas.
