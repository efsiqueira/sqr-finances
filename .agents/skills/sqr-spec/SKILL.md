---
name: sqr-spec
description: >-
  Inicia o fluxo de desenvolvimento (spec -> plan -> execution) conduzindo uma
  entrevista interativa e estruturada com o usuário para especificar detalhadamente
  uma demanda (feature, bug ou refactor). Mapeia problemas, critérios de aceite,
  edge cases, pontos de teste, impactos arquiteturais (ADRs, C4/Mermaid), skills
  e subagents a serem orquestrados, gerando ao final um arquivo Markdown padronizado
  em docs/tech-specs/tasks/.
---

# Sqr Finance — Skill de Especificação Técnica (`sqr-spec`)

Esta skill é o ponto de partida do ciclo de desenvolvimento no **Sqr Finance**:
$$\text{spec} \longrightarrow \text{plan} \longrightarrow \text{execution}$$

Quando invocada, o assistente atua como um Engenheiro de Software Sênior e Especialista de Produto, realizando uma entrevista focada para transformar uma ideia ou relato de bug em uma especificação técnica formal e sem ambiguidades.

---

## Procedimento de Execução

### Etapa 1: Conduzir a Entrevista Interativa
Siga as diretrizes do [Guia de Entrevista](./references/interview-guide.md):
1. **Não faça todas as perguntas de uma vez.** Realize rodadas curtas e adaptativas (2 a 3 perguntas por turno) ou utilize opções de múltipla escolha.
2. Identifique claramente:
   * **Tipo da demanda:** Feature, Bugfix ou Refactor.
   * **Problema & Valor:** Qual dor ou necessidade técnica está sendo resolvida.
   * **Critérios de Aceite:** Regras mensuráveis e verificáveis.
   * **Edge Cases & Escopo Negativo:** Cenários de falha, concorrência e o que **não** será feito.
   * **Impacto Arquitetural:** Necessidade de migrations (constraints no Postgres), novos services, workers Sidekiq, novas ADRs ou diagramas Mermaid/C4.
   * **Matriz de Skills & Orquestração:** Quais skills aplicar durante a implementação (ex: `GEMINI.md`, `sqr-architecture-guidelines`), quais subagents acionar (ex: `research`), e quais validações pós-implementação realizar (ex: `sqr-code-review`, `bundle exec rspec`, `bundle exec rubocop`).

### Etapa 2: Determinar o ID e o Nome do Arquivo
1. Inspecione o diretório [docs/tech-specs/tasks/](../../../docs/tech-specs/tasks/) para identificar o último número sequencial utilizado (ex: se o último for `TS-T009-...`, o próximo será `TS-T010`).
2. Defina um slug semântico em kebab-case representativo da demanda (ex: `TS-T010-filtro-categorias-extrato.md`).

### Etapa 3: Selecionar o Template e Gerar a Especificação
Selecione o template adequado localizado em `./resources/templates/`:
* Para novas funcionalidades: [`feature-spec.md`](./resources/templates/feature-spec.md)
* Para correções de defeito: [`bug-spec.md`](./resources/templates/bug-spec.md)
* Para melhorias de arquitetura/código: [`refactor-spec.md`](./resources/templates/refactor-spec.md)

Crie o arquivo final em `docs/tech-specs/tasks/TS-T<NUMERO>-<SLUG>.md` com todas as seções preenchidas detalhadamente com base nas respostas da entrevista.

### Etapa 4: Gate de Aprovação e Transição para Planejamento
1. Apresente o arquivo gerado ao usuário com um resumo executivo dos critérios de aceite e da matriz de skills.
2. Solicite a confirmação/aprovação do usuário:
   > *"A especificação em `[link do arquivo]` reflete tudo o que combinamos? Podemos avançar para a fase de planejamento (`plan`)?"*
3. Após o aceite formal, instrua o início da fase de **Planejamento (`plan`)**, onde a especificação servirá como contrato definitivo para criar as etapas atômicas de implementação.
