# TS-004: Layout estável no Dashboard (correção de bug)

- **Tracker:** Artia, atividade `34311734` (projeto SQR Finances), status Pendente
- **Base analisada:** `origin/master` em `f4cc344` (PR #84). A branch da correção deve sair dela, não da `master` local.
- **Protótipo:** não precisa. Em 1440px a barra continua em uma linha, como no desenho atual.
- **Entrega:** 1 PR, 2 a 3 arquivos de produção

## 1. Problema e reprodução

| # | Relato | Como reproduzir |
|---|--------|-----------------|
| B1 | O menu Dia/Mês/Ano muda de posição e o conteúdo desloca para o lado | Em `/dashboard` a 1280px, alternar Dia, Mês, Ano e Personalizado |
| B2 | A tela "dança" ao abrir o drawer | Ter movimentações suficientes para rolar a página e abrir "Nova Movimentação" ou "Editar" |
| B3 | O texto sob "Visão Geral" empurra os componentes | Navegar entre meses (ex.: Março, Maio, Setembro) |

## 2. Medições

Feitas em cópia isolada da barra, com o CSS compilado do app, PT-BR, 3 recorrências de exemplo e barra lateral simulada. **Não foram feitas no Dashboard logado.** A barra lateral, o layout e a view do Dashboard são os mesmos entre a `master` local e `origin/master` nos trechos medidos.

A 1280px, entre os períodos testados:

| Elemento | Menor | Maior |
|----------|-------|-------|
| Largura do bloco "Visão Geral" | 160px (Ano) | 292px (Personalizado) |
| Posição x do menu Dia/Mês/Ano | 460px | 592px |
| Posição x da seta "próximo" | 909px | 1063px |

Outros achados:

- **Sobreposição a 1280px:** o botão "Hoje" cobre "+ Nova Movimentação" em até 72px (dia passado com nome longo).
- **Rolagem lateral:** a página estoura em até 364px a 768px e até 132px a 1024px, com valor diferente por período.
- **Celular (360 e 390px):** a posição vertical é estável; só a seta "próximo" varia de x (169 a 214px).
- **Barra de rolagem** (página sintética, barra de 15px): travar a rolagem desloca o conteúdo centralizado em 7,5px. Com `scrollbar-gutter: stable` o deslocamento é 0px.

## 3. Causa provável

**B1 e B3, em `app/views/dashboard/index.html.erb`:**

- O bloco do título é `shrink-0` com texto `whitespace-nowrap`; sua largura segue o tamanho da data. Tudo à direita é empurrado.
- O rótulo do navegador tem só `min-w-[116px]` e cresce com o texto.
- "Hoje" só existe fora do período atual, e o Personalizado troca o navegador por outro elemento.
- A barra força uma linha a partir de `sm`/`xl`, sem caber nessas larguras.

**B2 (e parte de B1):** `drawer_controller.js` e `modal_controller.js` aplicam `overflow-hidden` no `body`, o que remove a barra de rolagem e alarga a página. O mesmo efeito ocorre ao alternar entre um período com rolagem e outro sem.

## 4. Comportamento esperado por largura

Regra geral: largura e posição dependem **somente da largura da tela**, nunca do texto, do período ou do idioma.

| Largura | Arranjo da barra |
|---------|------------------|
| `< 640px` | Título; menu em largura total; linha com navegador (ocupa o que sobra) e espaço de "Hoje" |
| `640px` a `1439px` | Linha 1: título à esquerda, "+ Nova Movimentação" à direita. Linha 2: menu e navegador, quebrando igual em todos os períodos |
| `>= 1440px` | Uma linha, como hoje |

- Bloco do título com largura fixa, suficiente para "28 de Setembro de 2026" mais o contador de recorrências (referência: 18rem).
- Navegador com largura fixa a partir de 640px (referência: 15rem). A pílula do Personalizado ocupa a mesma caixa.
- "Hoje" tem espaço sempre reservado; no período atual fica invisível e fora da ordem do teclado.
- O espaço da barra de rolagem é sempre reservado (sugestão: `html { scrollbar-gutter: stable; }`), valendo para todas as telas.

## 5. Critérios de aceite

Medir com `getBoundingClientRect`. Tolerância: 1px. Larguras: 360, 390, 768, 1024, 1280, 1440 e 1920px.

- **CA-01** Dado o mesmo usuário e idioma, quando alterno Dia, Mês, Ano e Personalizado, então x, y, largura e altura do menu, do navegador (ou pílula) e do botão de nova movimentação são iguais.
- **CA-02** Dado Dia, Mês ou Ano, quando uso "anterior" e "próximo", então as duas setas não mudam de posição (incluindo os 12 meses, em PT-BR e EN).
- **CA-03** Dado qualquer mês ou dia, quando o texto sob "Visão Geral" muda, então a largura do bloco e a posição dos demais itens não mudam, e o texto não é cortado.
- **CA-04** Dado o período atual e um passado, quando comparo, então o espaço de "Hoje" é o mesmo.
- **CA-05** Dado qualquer largura e período, então `scrollWidth == clientWidth` na página e nenhum controle se sobrepõe a outro.
- **CA-06** Dado período sem erro de filtro, quando troco a opção, então os cards de métricas mantêm o mesmo topo, x e largura.
- **CA-07** Dado um navegador com barra de rolagem fixa e lista longa, quando abro e fecho o drawer (criar e editar) ou o modal de perfil, então título, barra e cards deslocam 0px, e o fundo continua sem rolar.
- **CA-08** Dado um período com rolagem vertical e outro sem, quando alterno, então o deslocamento horizontal é 0px.
- **CA-09** Dado o drawer aberto, então não aparece faixa clara à direita do fundo escurecido, nos temas claro e escuro. Verificar no navegador, pois o espaço reservado pode não ser coberto pelo fundo.
- **CA-10** Dado os drawers de Dashboard, Recorrências e Planos, então foco, Esc, clique no fundo e envio continuam como antes, e nenhum deles desloca a página.
- **CA-11** Dado o PR, então `bundle exec rspec` e `bundle exec rubocop` passam.

## 6. Arquivos previstos

- `app/views/dashboard/index.html.erb`: estrutura e larguras da barra.
- `app/assets/tailwind/base.css`: reserva da barra de rolagem.
- `app/assets/tailwind/components.css`: apenas se as larguras fixas virarem classe.
- `spec/requests/dashboard_spec.rb`: "Hoje" presente e invisível no período atual; estrutura igual entre períodos.

Não há testes de sistema (`spec/system`) no repositório: CA-01 a CA-10 são validados no navegador pelo QA.

## 7. Fora de escopo

- Redesenho visual, cores, cards, gráficos, extrato e barra de ações em massa.
- Regras de período e formato das datas.
- Funcionalidades das telas de Planos (só a regressão do CA-10).
- Posição da rolagem após trocar de período.
- Arquivos hoje não commitados no repositório.
