---
name: sqr-code-review
description: >-
  Atua como o gate de qualidade pós-implementação no ciclo (spec -> plan -> execution -> review -> PR).
  Dispara em paralelo dois subagentes especializados (um para conformidade arquitetural e outro
  para caça de bugs e edge cases) sobre o git diff. Quando aprovado, consolida os commits,
  realiza git push e gera/cria o Pull Request utilizando o template oficial em .github/pull_request_template.md.
---

# Sqr Finance — Skill de Code Review Dual & Entrega de PR (`sqr-code-review`)

Esta skill atua no encerramento da fase de implementação:
$$\text{spec} \;\longrightarrow\; \text{plan} \;\longrightarrow\; \text{execution} \;\longrightarrow\; \mathbf{sqr\text{-}code\text{-}review} \;\longrightarrow\; \mathbf{pull\text{-}request}$$

Ela realiza uma auditoria em profundidade através de **dois subagentes atuando em paralelo**, garantindo conformidade arquitetural estrita e robustez contra bugs/regressões antes de consolidar os commits, efetuar o `push` e abrir a Pull Request.

---

## Procedimento de Execução

### Etapa 1: Inspecionar o Escopo das Alterações
1. Identifique o branch atual, o histórico recente e os arquivos alterados:
   ```bash
   git status --short
   git diff HEAD~1 # ou git diff master...HEAD
   ```
2. Identifique a especificação técnica de referência em `docs/tech-specs/tasks/TS-T<ID>-<slug>.md`.

### Etapa 2: Executar Checagens de Automação
Antes de delegar aos subagentes, garanta que a automação básica está saudável:
1. **RuboCop:** `bundle exec rubocop`
2. **RSpec:** `bundle exec rspec`
*Se houver falhas imediatas de compilação, sintaxe ou specs quebrando, aponte-as de imediato para correção.*

---

### Etapa 3: Disparar Revisão Dual em Paralelo com Subagentes

Dispare **dois subagentes simultaneamente** utilizando a ferramenta `invoke_subagent` com o `git diff` e o contexto da tarefa:

#### 🤖 Subagente 1: Conformidade Arquitetural & Padrões
* **Role:** `Architectural Compliance Auditor`
* **TypeName:** `self` (ou subagente dedicado)
* **Foco da Análise:**
  * Conformidade estrita com [`GEMINI.md`](../../../GEMINI.md).
  * **Multi-tenancy:** Toda e qualquer consulta está encadeada em `Current.user`? Há risco de enumeração? Retorna 404 em cross-tenant?
  * **Controllers Magros & Domain Services:** Controllers mantêm-se enxutos? DTOs imutáveis via `Data.define`?
  * **PostgreSQL:** Constraints `NOT NULL`, `CHECK`, precisão `NUMERIC(12,2)` e integridade referencial.
  * **Hotwire:** Uso correto de Turbo Streams e Stimulus restrito ao cosmético.

#### 🐛 Subagente 2: Bug Hunter & Caça a Edge Cases
* **Role:** `Bug Hunter & Edge Case Auditor`
* **TypeName:** `self` (ou subagente dedicado)
* **Foco da Análise:**
  * **Potenciais Bugs:** Valores nulos/inesperados, divisões por zero, conversões de tipo incorretas, regressões silenciosas.
  * **Concorrência & Idempotência:** Condições de corrida em chamadas simultâneas, tratamento correto de `ActiveRecord::RecordNotUnique`.
  * **Edge Cases Omitidos:** Situações de virada de mês/ano, datas retroativas, timezone UTC vs local, cancelamento abrupto de transações.
  * **Falhas de Validação:** Entradas maliciosas ou inesperadas não tratadas nos models ou services.

---

### Etapa 4: Consolidação dos Achados e Veredito
Consolide os relatórios retornados pelos dois subagentes no template [`code-review-report.md`](./resources/templates/code-review-report.md):

* **Se houver BUGS ou VIOLAÇÕES ARQUITETURAIS:**
  1. Emita o veredito **REPROVADO**.
  2. Apresente a lista prioritária de correções e bloqueie a criação do PR até a devida correção e reteste.
* **Se tudo estiver em conformidade:**
  1. Emita o veredito **APROVADO**.
  2. Prossiga imediatamente para a **Etapa 5**.

---

### Etapa 5: Commits, Push e Criação da Pull Request

Com o código 100% aprovado pelos dois agentes:

1. **Commit das Alterações:**
   * Prepare mensagens de commit semânticas (`feat: ...`, `fix: ...`, `refactor: ...`).
   * Execute:
     ```bash
     git add .
     git commit -m "feat(modulo): descricao objetiva da tarefa"
     ```

2. **Push para o Repositório:**
   * Envie os commits para a branch de trabalho:
     ```bash
     git push -u origin <nome-da-branch>
     ```

3. **Geração do Corpo da Pull Request:**
   * Leia o template oficial [`.github/pull_request_template.md`](../../../.github/pull_request_template.md).
   * Preencha todas as seções:
     * **Identificação:** Task ID, Branch, Base, Módulos Afetados, Requisitos e ADR Relacionada.
     * **Objetivo:** Contextualização clara das mudanças.
     * **O que foi feito?:** Blocos lógicos das entregas com arquivos relevantes.
     * **Como Testar?:** Instruções exatas passo a passo com comandos do Docker, Rails e RSpec.
     * **Definition of Done (DoD):** Checklist preenchido com 100% de conformidade.
     * **Referências:** Links relativos para Tech Spec, PRD, HLD e ADRs.

4. **Abertura do PR com GitHub CLI (`gh`):**
   * Execute o comando para criar a Pull Request:
     ```bash
     gh pr create --title "<Tipo>(<Escopo>): <Descrição do PR>" --body-file <caminho-do-corpo-gerado> --base master
     ```
   * Apresente ao usuário o link do PR criado no GitHub.
