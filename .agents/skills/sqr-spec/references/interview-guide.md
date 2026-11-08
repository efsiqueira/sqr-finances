# Guia de Entrevista para Especificação Técnica (`sqr-spec`)

Este guia orienta o agente na condução da entrevista interativa com o usuário.

---

## Princípios da Entrevista

1. **Interatividade Ágil:** Não bombardeie o usuário com uma lista estática de 10 perguntas. Faça perguntas focadas em rodadas curtas (máximo 2 a 3 perguntas por turno) ou use a ferramenta de múltipla escolha quando as opções forem claras.
2. **Contexto Pré-Existente:** O agente deve checar os arquivos existentes do projeto (`docs/tech-specs/`, `docs/adrs/`, `GEMINI.md`) para não perguntar o que já está documentado.
3. **Escopo Negativo Obrigatório:** Sempre questione o que **não** faz parte da entrega para evitar desvio de escopo (*scope creep*).

---

## Roteiro das Rodadas

### Rodada 1: Classificação & Propósito Central
* **Pergunta 1.1:** Qual é o tipo da demanda? (`Feature`, `Bugfix`, `Refactor` ou `Tech Debt`).
* **Pergunta 1.2:** Em uma ou duas frases, qual é o objetivo central e qual dor do usuário ou necessidade técnica estamos resolvendo?

### Rodada 2: Regras de Negócio, Critérios de Aceite & Edge Cases
* **Pergunta 2.1:** Quais são as regras de validação ou condições essenciais para considerar a tarefa concluída?
* **Pergunta 2.2:** Há algum cenário de borda conhecido (ex: dados em branco, requisições duplicadas, datas retroativas, concorrência)?
* **Pergunta 2.3:** O que explicitamente **NÃO** deve ser feito nesta entrega?

### Rodada 3: Arquitetura, Governança & Skills
* **Pergunta 3.1:** Haverá impacto estrutural no banco de dados (novas tabelas, colunas, constraints) ou criação de um novo serviço/worker?
* **Pergunta 3.2:** Essa decisão merece uma nova ADR ou atualização de diagrama arquitetural (C4/Mermaid)?
* **Pergunta 3.3:** Quais skills ou subagents devem ser envolvidos durante e após o desenvolvimento (ex: code review, auditoria de dependências)?

---

## Finalização e Geração do Documento

1. O agente identifica o próximo ID disponível em `docs/tech-specs/tasks/` (ex: `TS-T010-<slug>.md`).
2. O agente sintetiza as respostas e preenche o template correspondente.
3. O agente grava o arquivo em `docs/tech-specs/tasks/TS-T<ID>-<slug>.md`.
4. O agente apresenta o resumo ao usuário para aprovação formal antes de seguir para a fase de planejamento (`plan`).
