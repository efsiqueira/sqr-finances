# Spike Report: SPIKE-S001 — Dashboard com Grid de Widgets Móveis e Redimensionáveis

- **ID do Spike:** `SPIKE-S001-dashboard-widgets-grid-customizavel`
- **Data:** 2026-11-09
- **Autor / Investigador:** Sqr Finance Architecture & Research
- **Origem / Atividade Artia:** [Atividade #34017471](https://app.artia.com/a/6797073/f/6797078/activities/34017471)
- **Status:** [x] Concluído (Rejeitar) | [x] Concluído (Pivotar Recomendado)
- **Timebox:** 4 horas (Estudo arquitetural, viabilidade técnica de frontend e análise de produto/UX)
- **Branch de Prova de Conceito (se houver):** N/A (Estudo conceitual e documental deliberado sem código em produção, conforme especificado na demanda)

---

## 1. Contexto & Motivação

A demanda registrada na atividade Artia #34017471 propõe avaliar a viabilidade de transformar a tela principal do Dashboard do **Sqr Finance** em uma interface baseada em grid livre, na qual os componentes visuais (métricas de saldo/totais, gráficos de fluxo de caixa, formulário de lançamento e extrato de transações) possam ser reposicionados, arrastados e redimensionados livremente pelo usuário final (estilo widgets de BI / Grafana / Trello).

O objetivo deste Spike é analisar profundamente:
1. **Viabilidade Técnica:** A convivência entre bibliotecas de grid livre/drag & drop com o ecossistema do Sqr Finance — **Rails 8, Hotwire (Turbo Frames + Turbo Streams), Importmap e Tailwind CSS**.
2. **Impacto Arquitetural e de Integridade:** Como essa dinâmica afeta o fluxo de mutações atômicas definido na [ADR-003](../adrs/ADR-003-server-driven-reactive-ui-with-rails-8-and-hotwire.md) e a persistência de estado do usuário conforme [`GEMINI.md`](../../GEMINI.md).
3. **Viabilidade de Produto e UX:** Avaliar criticamente se a funcionalidade agrega valor prático e tangível ao usuário final ou se introduz atrito cognitivo, problemas de usabilidade mobile e débito técnico desproporcional.

---

## 2. Perguntas-Chave a Responder (Hipóteses)

| ID | Pergunta de Pesquisa / Hipótese | Critério de Validação | Resultado Obtido |
|:---:|---|---|:---:|
| **H1** | Uma biblioteca de grid drag-and-drop 2D (ex: Gridstack.js, Interact.js) convive de forma estável com substituições atômicas de Turbo Streams e renderização de Turbo Frames? | O DOM manipulado pela biblioteca de grid não pode ser corrompido ou perder classes/posicionamentos absolutos quando ocorrerem mutações via Turbo Stream (`create.turbo_stream.erb`, etc.). | **REFUTADA** |
| **H2** | O ecossistema Rails 8 + Importmap suporta nativamente grids redimensionáveis sem exigir pipeline de build Node.js (Vite/esbuild/webpack)? | Biblioteca e dependências (drag/drop + resize handles) devem rodar com módulos ESM limpos via pin em `config/importmap.rb`. | **PARCIALMENTE VALIDADA** (Suporta bibliotecas simples, mas engines completas de grid exigem polyfills e CSS externo intrusivo) |
| **H3** | A experiência de redimensionamento e reorganização livre de grid é funcional e útil em dispositivos móveis (smartphones/touch)? | O grid responsivo deve permitir manipulação por toque sem conflitar com o scroll da página e sem quebrar os gráficos (`Chart.js`) e a tabela de extrato em telas menores que 768px. | **REFUTADA** |
| **H4** | O valor de negócio percebido pelo usuário de um app de finanças pessoais compensa a complexidade de manter estados de coordenadas (x, y, w, h) por usuário? | Existência de casos de uso reais que justifiquem o atrito de configuração manual de layout para um conjunto fixo de apenas 4 componentes primários. | **REFUTADA** |

---

## 3. Alternativas Técnicas Investigadas

### Alternativa A: Grid Livre 2D com Drag & Drop e Resize (ex: Gridstack.js / Interact.js)
* **Descrição:** Integrar uma engine de grid dinâmico client-side. Cada bloco do dashboard (formulário, métricas, gráficos, extrato) torna-se um widget encapsulado com coordenadas `(x, y, w, h)`. As alterações são enviadas via endpoint `PATCH /user_preferences/dashboard_layout` ou salvas no `localStorage`.
* **Prós:**
  * Máxima liberdade visual para usuários avançados em telas desktop ultrawide.
  * Efeito visual moderno estilo painel de BI / analytics.
* **Contras:**
  * **Conflito Severo com Hotwire:** As mutações do `TransactionsController` (criação, edição, exclusão de transações) utilizam Turbo Streams direcionados a IDs específicos (`#dashboard_metrics`, `#transactions_table_body`, `#transaction_form_container`). Bibliotecas como Gridstack injetam tags `style`, classes dinâmicas e wrappers de posicionamento absoluto. Quando o Turbo Stream substitui o nó HTML, o wrapper perde sincronia com o motor do grid, gerando quebras de layout, sobreposições ou necessidade de reexecutar rotinas de inicialização a cada mutação.
  * **Quebra de Gráficos e Tabelas:** Ao redimensionar um widget com `Chart.js` ou a tabela de transações, o canvas requer recálculo manual de resize (`chart.resize()`). A tabela de extrato possui colunas mínimas de data, descrição, categoria e valor; diminuir a largura do widget quebra a legibilidade.
  * **Mobile Inviável:** Em telas de smartphone (< 640px), o grid precisa ser obrigatoriamente colapsado em 1 coluna estática. Drag & drop por toque compete diretamente com o gesto de rolagem (scroll vertical), gerando frustração severa.
  * **Complexidade de Persistência:** Exigiria migração para armazenar JSONB com coordenadas por breakpoint (`desktop`, `tablet`, `mobile`) escopado em `Current.user`.
* **Aderência ao GEMINI.md:** **Incompatível / Baixa** (viola o princípio de que o Stimulus JS deve ser reservado estritamente para comportamentos cosméticos e introduz alto acoplamento client-side de estado).

---

### Alternativa B: Dashboard Modular com Reordenação Vertical Simples e Toggles de Visibilidade (SortableJS + Stimulus)
* **Descrição:** Manter o layout responsivo em colunas baseado em Tailwind CSS, mas permitir que o usuário ordene os blocos verticalmente (arrastando cards de cima para baixo) e ative/desative a visibilidade de blocos específicos (ex: ocultar o gráfico de fluxo de caixa ou colapsar o atalho de automação de recorrências).
* **Prós:**
  * Utiliza biblioteca extremamente leve (`SortableJS`, ~10KB), com excelente suporte a ESM no Importmap.
  * Não interfere nas coordenadas de largura/altura, respeitando o grid responsivo do Tailwind.
  * Menor risco de conflito com Turbo Streams, pois os contêineres mantêm fluxo normal de documento (`display: block` / `flex`).
  * Persistência simples: apenas um array de strings com a ordem dos IDs (`["metrics", "charts", "transactions"]`) e um conjunto de flags booleanas de visibilidade.
* **Contras:**
  * Não entrega o redimensionamento livre de largura/altura pedido originalmente na atividade.
  * Ainda exige persistência de preferências de usuário e reconciliação após renderização do servidor.
* **Aderência ao GEMINI.md:** **Média / Aceitável**.

---

### Alternativa C: Layout Estruturado, Simétrico e Focado em Tarefas (Status Quo Aprimorado)
* **Descrição:** Manter o layout atual desenhado na [ADR-003](../adrs/ADR-003-server-driven-reactive-ui-with-rails-8-and-hotwire.md): Split Grid simétrico com formulário fixo e atalhos na coluna esquerda (`col-span-3` a `col-span-4`) e painel de análise (métricas, gráficos e extrato paginado) na coluna principal (`col-span-8` a `col-span-9`).
* **Prós:**
  * **Zero Overhead de Código:** Nenhuma biblioteca externa de drag/drop, zero código Stimulus complexo para gerenciar drag listeners.
  * **Zero Risco de Regressão com Turbo:** Compatibilidade perfeita com o fluxo de mutações atômicas via Turbo Stream (`create.turbo_stream.erb`, etc.).
  * **Responsividade Nativa:** Adapta-se impecavelmente de telas mobile de 360px a monitores 4K sem qualquer quebra de canvas ou corte de dados.
  * **Design Opinionated:** O usuário entra no app para gerenciar dinheiro de forma rápida e segura, sem ter o trabalho de "montar sua própria tela".
* **Contras:**
  * A posição dos blocos é fixa e determinada pela aplicação.
* **Aderência ao GEMINI.md:** **Total (100%)**.

---

## 4. Resultados da Análise Técnica & Evidências

### 4.1 Ciclo de Vida do Hotwire vs. Motores de Grid 2D

No Sqr Finance, as operações de criação de transações emitem Turbo Streams com múltiplas substituições coordenadas:

```erb
<!-- app/views/transactions/create.turbo_stream.erb -->
<%= turbo_stream.remove "empty_transactions_row" %>
<%= turbo_stream.prepend "transactions_table_body", partial: "transactions/row", locals: { transaction: @transaction } %>
<%= turbo_stream.replace "dashboard_metrics", partial: "dashboard/metrics", locals: { metrics: @metrics } %>
<%= turbo_stream.update "transaction_form_container", partial: "transactions/form", ... %>
```

Quando um motor como Gridstack ou Muuri é acoplado:
1. Ele envolve os nós em elementos `<div class="grid-stack-item" gs-x="0" gs-y="0" gs-w="6" gs-h="4">`.
2. Ao disparar `<%= turbo_stream.replace "dashboard_metrics" %>`, o Turbo substitui o elemento no DOM por HTML puro vindo do servidor.
3. Isso remove os event listeners e classes calculadas dinamicamente pelo motor JS, fazendo com que o widget "salte" de posição, perca o resize handle ou desapareça do fluxo de cálculo de colisão da biblioteca.
4. Para contornar isso, seria necessário criar um Stimulus controller complexo interceptando eventos `turbo:before-stream-render`, destruindo instâncias do grid e reconstruindo o layout a cada clique de "Salvar Transação". Isso viola gravemente a diretriz de **Controllers Enxutos e Stimulus apenas para fins cosméticos**.

### 4.2 Densidade de Informação e Catálogo de Widgets

Sistemas que adotam grids redimensionáveis (Grafana, Jira Dashboards, Datadog) possuem um catálogo amplo com **dezenas ou centenas de widgets opcionais** (logs, gráficos temporais variados, alertas, contadores de tickets).

No **Sqr Finance**, o Dashboard é enxuto e intencional, composto por apenas **4 seções funcionais essenciais**:
1. Filtro temporal (Barra superior)
2. Formulário de lançamento rápido + Automação de recorrências
3. Cards de indicadores consolidados (Receitas, Despesas, Balanço, Saldo Acumulado)
4. Gráficos de análise + Tabela de extrato detalhado

Permitir que o usuário redimensione o formulário ou encolha o extrato não traz utilidade funcional: apenas desconfigura o alinhamento visual, gera espaços em branco desnecessários e aumenta a frustração de uso.

### 4.3 Experiência em Dispositivos Móveis (Mobile First)

Em dispositivos móveis (que representam mais de 50% dos acessos em sistemas de controle financeiro pessoal/SMB):
* Grids bidimensionais não possuem espaço físico para arrasto horizontal.
* Ações de resize com touch handles colidem com o gesto padrão de scroll da página.
* O padrão universal de indústria em mobile é forçar um layout de pilha vertical de 1 coluna.
* Logo, toda a complexidade de drag/drop e resize existiria exclusivamente para telas desktop, penalizando a performance mobile com scripts desnecessários.

---

## 5. Matriz Comparativa de Decisão

| Critério de Avaliação | Alternativa A: Grid Livre 2D | Alternativa B: Reordenação Vertical Leve | Alternativa C: Status Quo (Design Fixo Otimizado) |
|---|:---:|:---:|:---:|
| **Compatibilidade Hotwire / Turbo Streams** | Crítica (Quebras frequentes de DOM) | Média / Boa | Perfeita (Nativa) |
| **Suporte em Importmap (Sem Node/Bundler)** | Problemática (Exige UMDs e CSS pesado) | Excelente (SortableJS ESM) | Perfeita (Zero dependência) |
| **Experiência Mobile / Touch** | Incompatível (Anti-pattern de UX) | Razoável | Excelente (Responsivo nativo) |
| **Sobrecarga de Manutenção & Bugs** | Muito Alta | Média | Nenhuma |
| **Valor Real Agregado ao Usuário** | Muito Baixo (Atrito cosmético) | Baixo / Médio | Alto (Foco em velocidade e clareza) |
| **Aderência às Diretrizes `GEMINI.md`** | Incompatível | Média | Total |

---

## 6. Recomendação Técnica Final & Handoff

### Veredito:
> **REJEITADO (No-Go)** para a implementação de Grid 2D livre com resize e drag-and-drop.  
> **PIVOTAR (Recomendado):** Caso haja desejo futuro de personalização, priorizar personalização não-intrusiva (como visibilidade/colapsamento de blocos ou personalização de métricas).

### Justificativa Arquitetural e de Produto:
1. **Desalinhamento com o Propósito do Produto:** O Sqr Finance é um software de gestão financeira cuja premissa central é fornecer visibilidade imediata de receitas, despesas e saldos com latência sub-100ms. Transformar a tela em uma "área de trabalho montável" gera carga cognitiva desnecessária ao usuário sem adicionar nenhum recurso financeiro útil.
2. **Incompatibilidade Fundamental com Turbo Streams:** O motor de atualização reativo do Rails substitui fragmentos HTML do DOM sob demanda. Acoplar um gerenciador de layout absoluto em JavaScript introduz uma batalha contínua entre o servidor (que dita o HTML) e o script cliente (que recalcula coordenadas e wrappers), gerando bugs visuais intermitentes e difíceis de testar.
3. **Inutilidade no Mobile:** Em telas menores que 768px, o grid livre precisa ser desativado para garantir a usabilidade, tornando o esforço e a complexidade técnica injustificáveis para o público em smartphones.

### Próximos Passos & Encaminhamentos:
1. **Atualização da Demanda no Artia (Atividade #34017471):**
   * Encerrar a atividade como **Estudo Concluído — Não Viável / Desaconselhado**.
   * Registrar o resumo deste parecer técnico no comentário da atividade.
2. **Backlog de Melhorias Alternativas (O que faz sentido para o Dashboard no futuro):**
   * Se os usuários solicitarem personalização, avaliar futuramente a adição de:
     * Botão para colapsar/expandir a seção de gráficos.
     * Filtros salvos de transações favoritas.
     * Seleção de quais cartões de métricas exibir no resumo superior.
3. **Preservação do Histórico:** Manter este relatório formal em `docs/spikes/SPIKE-S001-dashboard-widgets-grid-customizavel.md` como referência arquitetural para decisões de frontend.
