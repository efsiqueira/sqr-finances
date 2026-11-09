# Diretrizes para Condução de Spikes Técnicos (`sqr-spike`)

Este guia orienta engenheiros e agentes na condução e documentação de **Spikes** (estudos exploratórios e Provas de Conceito) no **Sqr Finance**.

---

## 1. O que é um Spike no Sqr Finance?

Um **Spike** é uma atividade de investigação técnica com escopo estritamente delimitado e timebox definido, realizada para responder a incertezas arquiteturais ou tecnológicas antes de comprometer o time com especificações ou planos de implementação definitivos.

### Quando realizar um Spike?
- **Alta incerteza técnica:** Dúvida sobre viabilidade ou limites de uma tecnologia/gem/API externa.
- **Dilema arquitetural:** Múltiplas alternativas viáveis com trade-offs difíceis de prever sem código.
- **Risco de performance/escalabilidade:** Necessidade de prototipar e medir latência ou consumo de recursos antes de adotar.
- **Incompatibilidade potencial:** Avaliar convivência com o ecossistema Rails 8, Hotwire, PostgreSQL 16 ou Sidekiq 7.

### Quando NÃO realizar um Spike?
- Tarefas cujo caminho de implementação já é conhecido e mapeado (ir direto para `sqr-spec`).
- Correções de bugs pontuais com causa raiz identificada (usar `sqr-spec` com template de bug).
- Refatorações diretas sem dependências externas desconhecidas.

---

## 2. Princípios Mandatórios da Experimentação

1. **Timebox Rígido:** Um spike não busca perfectionismo no código. O objetivo é responder perguntas críticas e comprovar hipóteses no menor tempo possível.
2. **Isolamento de Ambiente:**
   - Provas de conceito devem ser conduzidas em branch descartável (`spike/<id>-<slug>`) ou em scripts no scratchpad.
   - É terminantemente proibido mesclar código exploratório diretamente na `master` ou subir migrations temporárias no banco operacional compartilhado.
3. **Alinhamento com as Diretrizes do Projeto (`GEMINI.md`):**
   - A solução investigada é compatível com o multi-tenancy lógico (`Current.user`)?
   - Viola o princípio de "Zero Saldo Estático"?
   - Adiciona acoplamento indevido ou quebra a filosofia de monólito modular com Hotwire?
4. **Conclusão com Decisão Executável:**
   - Todo spike deve concluir com uma recomendação assertiva: **Adotar (Go)**, **Rejeitar (No-Go)** ou **Pivotar**, acompanhada de evidências objetivas.

---

## 3. Roteiro de Condução

### Fase 1: Enquadramento
- Identificar as perguntas centrais (máximo 3 a 4 perguntas objetivas).
- Formular hipóteses testáveis (ex: *"A gem X consegue processar 10.000 registros sem estourar o limite de memória do container"*).
- Estipular o timebox (ex: 2h, 4h, 1 dia).

### Fase 2: Investigação & Prova de Conceito (PoC)
- Se necessário, acionar o subagente `research` para levantamento documental e benchmarks da comunidade.
- Escrever código exploratório mínimo suficiente para responder cada hipótese.
- Registrar métricas reais (tempo de resposta, uso de CPU/RAM, queries geradas, complexidade da API).

### Fase 3: Documentação & Handoff
- Consolidar os achados no relatório oficial em `docs/spikes/SPIKE-S<ID>-<slug>.md`.
- Se a recomendação for **Adotar**, o documento de spike serve de insumo direto para:
  1. Abertura de uma **ADR** formal (se houver decisão arquitetural duradoura).
  2. Invocação da skill `sqr-spec` para elaboração da especificação técnica definitiva.
