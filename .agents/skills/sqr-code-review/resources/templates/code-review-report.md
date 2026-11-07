# Template: Relatório de Code Review Dual & Entrega de PR (`sqr-code-review`)

- **Data da Revisão:** `<YYYY-MM-DD>`
- **Task ID:** `TS-T<NUMERO>-<SLUG>`
- **Branch:** `<nome-da-branch>`
- **Escopo / Arquivos Analisados:** `<git diff / lista de arquivos>`
- **Veredito Geral:** [ ] APROVADO | [ ] REPROVADO (Ajustes Mandatórios)

---

## 1. Resumo Executivo da Revisão
<!-- Síntese do resultado da auditoria paralela dos dois subagentes -->
...

---

## 2. Relatório do Subagente 1: Conformidade Arquitetural & Padrões
* **Auditor:** `Architectural Compliance Auditor`
* **Status:** [ ] Aprovado / [ ] Reprovado

### Checagens Mandatórias (`GEMINI.md`):
- [ ] **Multi-Tenancy (ADR-008):** 100% das queries escopadas em `Current.user` (sem `Model.find(params[:id])`).
- [ ] **Segurança 404:** Acesso cross-tenant levanta `ActiveRecord::RecordNotFound` (sem enumeração).
- [ ] **Controllers & Services (ADR-011):** Controllers enxutos, Domain Services puros, DTOs imutáveis via `Data.define`.
- [ ] **Banco de Dados (ADR-005, ADR-009):** `NOT NULL`, constraints `CHECK`, precisão `NUMERIC(12,2)`, chaves estrangeiras com ação explícita.
- [ ] **Idempotência & Sidekiq (ADR-002, ADR-004):** Chave composta em execuções, rescue de `ActiveRecord::RecordNotUnique`, parâmetros primitivos.
- [ ] **Hotwire (ADR-003):** Turbo Frames/Streams no lugar de SPAs; Stimulus apenas para cosmético.

* **Achados e Observações:**
  - ...

---

## 3. Relatório do Subagente 2: Bug Hunter & Edge Cases
* **Auditor:** `Bug Hunter & Edge Case Auditor`
* **Status:** [ ] Aprovado / [ ] Reprovado

### Inspeção de Robustez & Casos de Borda:
- [ ] **Risco de Null / Nil Pointer:** Tratamento adequado para valores nulos ou campos opcionais.
- [ ] **Condições de Corrida / Concorrência:** Comportamento sob requisições ou jobs simultâneos.
- [ ] **Datas & Fuso Horário:** Integridade em virada de mês/ano e timezone UTC vs local.
- [ ] **Regressões Silenciosas:** Impacto colateral em outros fluxos ou telas da aplicação.
- [ ] **Cobertura de Testes de Borda:** Todos os cenários de falha possuem spec no RSpec.

* **Achados e Riscos Identificados:**
  - ...

---

## 4. Automação & Ferramental

| Verificação | Comando | Resultado |
|---|---|---|
| **RSpec** | `bundle exec rspec` | [ ] 0 falhas |
| **RuboCop** | `bundle exec rubocop` | [ ] 0 ofensas |

---

## 5. Próximos Passos (Apenas se APROVADO)

- [ ] Commits semânticos realizados (`git commit -m "..."`).
- [ ] Branch sincronizada via `git push origin <branch>`.
- [ ] Pull Request gerada no padrão oficial de `.github/pull_request_template.md`.
- [ ] PR criada via GitHub CLI (`gh pr create`).
- **URL da PR Criada:** `https://github.com/.../pull/...`
