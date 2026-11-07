# Template: Refactor & Technical Debt Specification

- **ID da Tarefa:** `TS-T<NUMERO>-<SLUG>`
- **Tipo:** Refactor / Tech Debt (Melhoria Interna de Código)
- **Status:** Especificado (Aguardando Planejamento)
- **Data de Criação:** `<YYYY-MM-DD>`

---

## 1. Motivação da Refatoração
### 1.1 Estado Atual (O que precisa melhorar)
<!-- Descreva acoplamentos, complexidade ciclomática alta, violações de diretrizes ou gargalos de performance -->
...

### 1.2 Objetivo da Refatoração (Como deve ficar)
<!-- Descreva o novo design de código, extração de classes, serviços ou otimização de queries -->
...

---

## 2. Invariantes & Garantias de Não-Regressão
* **Contrato Externo:** A API / endpoints / Turbo Streams continuam respondendo com o mesmo formato e semântica?
* **Regras de Negócio Inalteradas:** Quais comportamentos devem permanecer estritamente idênticos?
* **Zero Alteração em Regras de Negócio:** Confirmar que não há nova regra sendo introduzida disfarçada de refatoração.

---

## 3. Critérios de Aceite
- [ ] Todo o comportamento existente é preservado.
- [ ] A nova estrutura segue rigorosamente as diretrizes em `GEMINI.md` (Thin Controllers, Services de Domínio puros, DTOs imutáveis).
- [ ] 100% dos testes existentes continuam passando sem alteração de asserções de negócio.

---

## 4. Estratégia de Testes
* [ ] Validação prévia da suíte existente (baseline de testes verdes).
* [ ] Adição de novos testes unitários para os componentes recém-extraídos.

---

## 5. Decisões Arquiteturais & Documentação
- [ ] Requer atualização ou criação de ADR?
- [ ] Requer atualização de diagramas Mermaid/C4?

---

## 6. Matriz de Skills & Orquestração de Agentes

### 6.1 Durante a Refatoração:
- `GEMINI.md`
- `sqr-architecture-guidelines`

### 6.2 Pós-Refatoração:
- Execução completa: `bundle exec rspec`
- Checagem estrita de estilo: `bundle exec rubocop`
- `sqr-code-review`

---

## 7. Hand-off para Planejamento
- [ ] Especificação de refatoração aprovada.
- [ ] Próximo passo: Fase de **Planejamento (`plan`)**.
