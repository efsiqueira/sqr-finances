---
name: sqr-spike
description: >-
  Conduz estudos exploratórios técnicos (Spikes) e Provas de Conceito (PoCs) com timebox
  definido para mitigar incertezas, validar hipóteses, avaliar bibliotecas/arquiteturas e
  gerar relatórios formais em docs/spikes/ que alimentam ADRs ou especificações técnicas (sqr-spec).
---

# Sqr Finance — Skill de Estudo de Spike & PoC (`sqr-spike`)

Esta skill atua na fase preliminar de pesquisa e descoberta tecnológica:
$$\mathbf{sqr\text{-}spike} \;\longrightarrow\; \text{sqr-spec} \;\longrightarrow\; \text{sqr-plan} \;\longrightarrow\; \text{execution} \;\longrightarrow\; \text{sqr-code-review}$$

Quando invocada, o assistente atua como um Arquiteto de Software e Engenheiro de Pesquisa, conduzindo uma investigação estruturada com timebox para responder a incertezas arquiteturais ou avaliar viabilidade técnica antes de se comprometer com especificações e implementações formais.

---

## Procedimento de Execução

### Etapa 1: Enquadramento do Spike & Formulação de Hipóteses
1. Identifique a dúvida técnica central com o usuário:
   * **Problema / Incerteza:** O que não sabemos? Qual é o risco arquitetural?
   * **Hipóteses a Testar:** Formule de 1 a 3 perguntas objetivas e mensuráveis (critérios de sucesso/falha).
   * **Timebox:** Defina um limite temporal rigoroso para a investigação (ex: 2h, 4h, 1 dia).
2. Verifique o histórico de ADRs em [docs/adrs/](../../../docs/adrs/) e especificações técnicas para não duplicar pesquisas já consolidadas.

### Etapa 2: Definição do ID e do Ambiente de Prova de Conceito (PoC)
1. Inspecione o diretório [docs/spikes/](../../../docs/spikes/) para identificar o próximo identificador sequencial (ex: `SPIKE-S001-<slug>.md`).
2. Isole o código da PoC:
   * **Opção Scratchpad:** Criar scripts rápidos em `.gemini/.../scratch/` ou runner do Rails (`bin/rails runner`).
   * **Opção Branch:** Caso exija alterações em arquivos do projeto, crie uma branch isolada:
     ```bash
     git checkout -b spike/S<ID>-<slug>
     ```
   * *Atenção:* Nunca misture código experimental na branch `master` nem crie migrations definitivas durante o spike.

### Etapa 3: Execução da Investigação & Teste das Hipóteses
1. Siga as [Diretrizes de Spike](./references/spike-guidelines.md).
2. Dispare pesquisas em paralelo:
   * Acione o subagente `research` caso necessite de ampla consulta na documentação de bibliotecas, artigos ou compatibilidade com Rails 8 / Ruby 3.3.
3. Conduza os testes práticos:
   * Verifique a aderência com as regras inegociáveis de [`GEMINI.md`](../../../GEMINI.md) (Multi-tenancy com `Current.user`, zero saldo estático, Hotwire, isolamento 404).
   * Colete métricas objetivas (latência, complexidade, consumo de memória, comportamento fail-open).

### Etapa 4: Síntese e Geração do Relatório do Spike
1. Preencha o template em [spike-report.md](./resources/templates/spike-report.md).
2. Salve o arquivo em `docs/spikes/SPIKE-S<ID>-<slug>.md`.
3. Certifique-se de que o documento inclui:
   * Respostas diretas para cada hipótese formulada.
   * Matriz comparativa entre alternativas avaliadas.
   * Veredito técnico inequívoco: **ADOTAR (Go)**, **REJEITAR (No-Go)** ou **PIVOTAR**.

### Etapa 5: Handoff e Próximos Passos
1. Apresente o relatório consolidado ao usuário destacando a recomendação técnica final.
2. Oriente os próximos passos conforme o resultado:
   * **Se Adotado com Impacto Arquitetural:** Redigir ou atualizar uma ADR em `docs/adrs/` e/ou acionar `sqr-spec` para iniciar a especificação formal da funcionalidade.
   * **Se Rejeitado:** Registrar o aprendizado e manter o status quo ou avaliar a segunda melhor alternativa.
   * **Se Pivotar:** Reformular as hipóteses ou ajustar o escopo de uma nova rodada de investigação.
