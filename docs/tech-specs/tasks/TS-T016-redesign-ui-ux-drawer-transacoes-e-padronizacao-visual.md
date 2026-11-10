# Especificação Técnica: TS-T016 - Redesign UI/UX: Slide-over Drawer de Transações, Harmonização do Header e Padronização de Cards

- **ID da Tarefa:** `TS-T016-redesign-ui-ux-drawer-transacoes-e-padronizacao-visual`
- **Tipo:** Refactor / UI-UX (Melhoria de Interface, Usabilidade e Consistência Visual)
- **Status:** Especificado (Aguardando Planejamento)
- **Data de Criação:** 2026-11-09
- **Severidade / Prioridade:** Média (Melhoria de Experiência do Usuário e Usabilidade)
- **Origem / Referência Externa:** Artia [#34027427](https://app2.artia.com/a/6797073/f/6797078/activities/34027427) (*"Melhorias visuais UI/UX"*)

---

## 1. Descrição do Problema & Motivação

### 1.1 Estado Atual (O que precisa melhorar)
1. **Desperdício de Espaço no Dashboard por Formulário Estático:**
   - Atualmente, o formulário de criação de transações (`app/views/transactions/_form.html.erb`) fica permanentemente renderizado em uma coluna lateral fixa à esquerda (`lg:col-span-4 xl:col-span-3`).
   - Isso consome de 25% a 33% da área útil da tela em monitores widescreen, mesmo durante todo o tempo em que o usuário está apenas visualizando métricas, conferindo gráficos ou analisando o extrato.
   - No mobile, o formulário empilha no topo ou consome espaço excessivo de scroll vertical antes da listagem.
2. **Assimetria e Poluição Visual no Header da Aplicação:**
   - No topo (`app/views/layouts/application.html.erb`), o grupo de itens utilitários à direita (seletor de idioma com bandeiras, botão de alternância dark/light mode, chip de perfil do usuário logado e botão de logout) possui alturas, paddings e alinhamentos divergentes (`p-2`, `py-1`, alturas visuais heterogêneas).
   - O botão de logout e o toggle de tema não compartilham a mesma baseline de altura da badge de perfil e do language switcher, resultando em um visual desalinhado e com aspecto de "código montado por partes / IA genérica".
3. **Inconsistência Visual nas "Boxes" / Cards:**
   - Os cards do Dashboard (Métricas, Gráficos, Extrato de Transações, Automação de Recorrências e lista de Recorrências) utilizam variações não padronizadas de classes Tailwind para paddings (`p-3`, `p-3.5`, `p-4`, `p-5`), raios de borda (`rounded-lg`, `rounded-xl`), cores de borda e tamanhos de fonte de título.
4. **Ergonomia e Fricção na Experiência Mobile:**
   - Usuários em dispositivos móveis precisam rolar a tela ou lidar com controles pequenos para cadastrar uma despesa ou receita rápida no dia a dia. Falta um gatilho de ação rápida com 1 toque (*Thumb-friendly Floating Action Button - FAB*).

---

## 2. Objetivo da Refatoração (Comportamento Esperado)

1. **Slide-over Drawer Lateral para Transações (Desktop e Mobile):**
   - Substituição do formulário embutido na coluna estática por um painel deslizante lateral (*Slide-over Drawer*) com backdrop translúcido suave.
   - O Drawer desliza a partir da lateral direita da tela com animação fluida (CSS transitions via Tailwind + Stimulus JS `drawer_controller.js`).
   - **Gatilhos de Abertura:**
     - **Desktop:** Botão de destaque `+ Nova Transação` posicionado estrategicamente na barra de controle do Dashboard (junto aos seletores de período).
     - **Mobile:** Botão Flutuante de Ação (*FAB - Floating Action Button*) posicionado no canto inferior direito (`fixed bottom-20 right-4 z-40`), ergonomicamente acessível ao alcance do polegar sem sobrepor a barra de navegação inferior (*Bottom Bar*).
   - **Reaproveitamento para Edição Completa:** O mesmo Drawer é utilizado tanto para `new` quanto para `edit` de transações, abrindo o formulário pré-carregado via Hotwire (`turbo_frame_tag "transaction_drawer"`).
   - **Fluxo de Submissão:**
     - Ao salvar com sucesso: o Drawer se fecha automaticamente, exibe toast de confirmação e atualiza as métricas, gráficos e listagem via Turbo Stream.
     - Ao ocorrer erro de validação: o Drawer permanece aberto com foco no formulário, exibindo os erros e mensagens de campo em vermelho sem fechar.
   - **Fechamento e Acessibilidade:** Suporte a fechamento ao clicar no backdrop escuro, no botão de fechar (`✕`), na tecla `Escape` (ESC) ou após o salvamento bem-sucedido.
2. **Harmonização Rigorosa do Header / Navbar Superior:**
   - Todos os elementos utilitários do canto superior direito (Language Switcher, Theme Toggle, Chip de Perfil e Botão Sair) passam a ter a **mesma altura padrão exata (`h-9` / 36px)**, centralização vertical estrita (`flex items-center`), raios de curvatura idênticos (`rounded-lg`) e hierarquia tipográfica proporcional.
3. **Dashboard Widescreen 100% Fluido e Espaçoso:**
   - Com a remoção do formulário lateral estático, a área principal do Dashboard expande-se para ocupar todo o espaço útil com elegância:
     - As métricas de topo e os gráficos de fluxo de caixa ganham maior largura e visibilidade.
     - A tabela de extrato passa a ter leitura fluida e espaçosa.
     - O atalho de automação de recorrências é convertido em um banner/card elegante de resumo ou link de ação rápida.
4. **Padronização Global das "Boxes" / Cards (Card Design Tokens):**
   - Unificação de todos os containers de conteúdo em um padrão semântico consistente:
     - Fundo e Borda: `bg-white dark:bg-slate-900 border border-slate-200/80 dark:border-slate-800`
     - Cantos e Sombra: `rounded-xl shadow-2xs`
     - Paddings: `p-4 sm:p-5`
     - Títulos de Seção: `text-xs font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400`
   - Aplicação consistente no Dashboard, Extrato, Gráficos e tela de Recorrências.

---

## 3. Invariantes & Garantias de Não-Regressão

* **Zero Alteração em Regras de Negócio e Cálculos:**
  - O cálculo dinâmico de saldos (`FinancialAggregationService`), agregações SQL e filtros temporais permanecem 100% inalterados (conforme ADR-001 e ADR-011).
* **Multi-Tenancy Lógico Estrito (ADR-008):**
  - Todas as chamadas continuam escopadas em `Current.user.transactions`. Tentativas de editar ou acessar transações inexistentes ou de outros usuários continuam retornando `ActiveRecord::RecordNotFound` (`404 Not Found`).
* **Preservação das Edições Rápidas Inline na Tabela:**
  - As funcionalidades de edição inline rápida na listagem (alteração rápida de título ao clicar, clique nas badges para alternar tipo de transação ou forma de pagamento) continuam funcionando normalmente na tabela de transações.
* **Compatibilidade com Hotwire (Turbo Stream & Frames):**
  - Os endpoints `POST /transactions` e `PATCH /transactions/:id` continuam respondendo a formatos HTML e Turbo Stream (`create.turbo_stream.erb`, `update.turbo_stream.erb`).
* **Zero Alteração no Schema / Banco de Dados:**
  - Nenhuma migration, constraint de PostgreSQL ou alteração estrutural no banco de dados.

---

## 4. Critérios de Aceite (CA)

- [ ] **CA-01 (Slide-over Drawer de Nova Transação):** Clicar no botão "+ Nova Transação" no Dashboard (ou no FAB no Mobile) abre suavemente o painel lateral deslizante da direita, com backdrop escurecido, trazendo o formulário pronto para preenchimento.
- [ ] **CA-02 (Fechamento Acessível do Drawer):** O Drawer pode ser fechado via clique no botão `✕`, clique fora no backdrop ou pressionando a tecla `Escape`.
- [ ] **CA-03 (Submissão e Turbo Stream no Drawer):**
  - Ao criar ou editar uma transação válida, a resposta Turbo Stream fecha o Drawer, emite toast/flash de notificação e atualiza a lista de transações, métricas e gráficos sem recarregar a página inteira.
  - Se houver falha de validação (ex: valor não preenchido ou inválido), o Drawer permanece aberto exibindo o feedback visual de erro.
- [ ] **CA-04 (Edição Completa via Drawer):** O botão "Editar" de uma linha na tabela de transações pode acionar o Drawer carregado com os dados da transação para edição detalhada.
- [ ] **CA-05 (Mobile FAB - Floating Action Button):** Em resoluções móveis (< 768px), é exibido um botão flutuante estilizado no canto inferior direito para acesso instantâneo ao cadastro de transação com o polegar, sem colidir visualmente com a barra inferior de navegação.
- [ ] **CA-06 (Harmonização do Header):** Os componentes utilitários à direita do Header (Language Switcher, Theme Toggle, Badge do Usuário e Botão Logout) possuem altura idêntica (`h-9`), alinhamento vertical estrito e acabamento visual coeso em temas claro (*light*) e escuro (*dark*).
- [ ] **CA-07 (Layout Fluido do Dashboard):** O Dashboard aproveita a largura total disponível sem a coluna fixa do formulário, aumentando a clareza visual dos gráficos, métricas e extrato.
- [ ] **CA-08 (Padronização Global das Boxes/Cards):** Os containers no Dashboard, Extrato e Recorrências seguem o padrão padronizado de cores, bordas, sombras e paddings.
- [ ] **CA-09 (Conformidade com a Suíte de Testes):** Todos os testes de models, services e requests existentes continuam 100% verdes (`bundle exec rspec`) e o código adere às convenções (`bundle exec rubocop`).

---

## 5. Arquitetura e Componentes Impactados

### 5.1 Diagrama de Interação do Drawer (Mermaid)

```mermaid
sequenceDiagram
    autonumber
    actor U as Usuário
    participant BTN as Botão "+ Nova Transação" / FAB Mobile
    participant DC as Stimulus DrawerController
    participant TF as Turbo Frame (drawer_container)
    participant TC as TransactionsController (Rails 8)
    participant TS as Turbo Stream Response
    participant UI as Dashboard UI (Métricas / Extrato)

    U->>BTN: Clica em "+ Nova Transação"
    BTN->>DC: Dispara evento de abertura
    DC->>DC: Remove classes 'translate-x-full', exibe backdrop
    DC->>TF: Carrega rota new_transaction_path via Turbo Frame
    TF->>TC: GET /transactions/new
    TC-->>TF: Renderiza transactions/_form dentro do Drawer

    U->>TF: Preenche valores e clica em "Salvar"
    TF->>TC: POST /transactions (com transaction params)
    alt Sucesso (Transação Válida)
        TC-->>TS: Retorna create.turbo_stream.erb
        TS->>UI: Atualiza métricas, gráficos e prependa nova linha no extrato
        TS->>DC: Dispara fechamento automático do Drawer e limpeza
        TS->>UI: Renderiza toast de confirmação
    else Erro de Validação
        TC-->>TF: Renderiza form com HTTP 422 Unprocessable Entity
        TF->>TF: Mantém Drawer aberto exibindo mensagens de erro
    end
```

### 5.2 Arquivos Impactados e Componentes Criados/Modificados

1. **Frontend / Stimulus:**
   - Criação de `app/javascript/controllers/drawer_controller.js`:
     - Gerencia abertura, fechamento, transições CSS (`opacity`, `translate-x`), tecla Escape e travamento suave de scroll no `body` quando o drawer estiver aberto.
2. **Layout Global:**
   - `app/views/layouts/application.html.erb`:
     - Harmonização das alturas dos botões do header (`h-9` uniforme para Theme Toggle, Language Switcher, User Chip e Logout).
     - Adição do container global ou parcial do Drawer (`turbo_frame_tag "transaction_drawer"`).
3. **Views do Dashboard:**
   - `app/views/dashboard/index.html.erb`:
     - Reestruturação do grid (remoção da coluna estática de formulário `col-span-3/4`).
     - Inclusão do botão de ação "+ Nova Transação" de destaque no topo.
     - Inclusão do botão flutuante FAB no mobile.
     - Reposicionamento harmonioso do card de automação de recorrências.
     - Ajuste na largura de gráficos e extrato.
4. **Views de Transações:**
   - `app/views/transactions/_form.html.erb`:
     - Ajuste para apresentação otimizada dentro do container do Drawer, com cabeçalho de Drawer (título + botão fechar `✕`) e footer de ações fixo ou contextual.
   - `app/views/transactions/create.turbo_stream.erb` e `update.turbo_stream.erb`:
     - Disparo do fechamento do Drawer ou reset de estado além dos updates de métricas e extrato.
   - `app/views/transactions/_row.html.erb`:
     - O botão de edição completa passa a direcionar para a abertura do Drawer (`edit_transaction_path(transaction)`).
5. **Padronização dos Cards (Recorrências e Extrato):**
   - `app/views/dashboard/_metrics.html.erb`, `app/views/dashboard/_charts.html.erb`, `app/views/transactions/_list.html.erb` e `app/views/recurrences/index.html.erb`.

---

## 6. Edge Cases & Escopo Negativo

### 6.1 Edge Cases Analisados
1. **Resolução de Telas Ultralargas (Widescreen 2K/4K):**
   - Com o layout liberado, garantir que os cards de métricas e os gráficos não fiquem excessivamente esticados, utilizando grids responsivos balanceados (`grid-cols-1 md:grid-cols-2 xl:grid-cols-4`).
2. **Responsividade em Telas Mobile Pequenas (iPhone SE, 320px–375px):**
   - O Drawer deve preencher 100% da largura em telas mobile (`w-full sm:max-w-md`), garantindo conforto total para digitação de teclado virtual sem transbordar horizontalmente.
3. **Múltiplos Cliques no Gatilho de Abertura:**
   - O controlador do Drawer deve ser idempotente, impedindo animações concorrentes ou duplicidade de backdrops.
4. **Foco e Teclado:**
   - Ao abrir o Drawer, o primeiro campo útil (ex: Título ou Valor) recebe foco; pressionar `Esc` fecha sem salvar.

### 6.2 Escopo Negativo (O que NÃO será feito)
* Não serão alteradas regras contábeis, cálculo dinâmico de saldos ou models (`Transaction`, `Recurrence`, `User`).
* Não serão alteradas as APIs internas nem adicionadas dependências externas pesadas (nenhuma gem adicional de UI ou biblioteca JS externa).
* Não serão eliminadas as edições inline rápidas da tabela de transações (elas continuarão funcionando como atalho ágil).

---

## 7. Estratégia de Testes & Validação de Qualidade

1. **Testes Automatizados (RSpec):**
   - Execução integral da suíte de testes de sistema, request e controllers:
     ```bash
     bundle exec rspec spec/requests/transactions_spec.rb spec/system/
     bundle exec rspec
     ```
   - Assegurar que requisições Turbo Stream continuam respondendo status `200 OK` (ou `422 Unprocessable Entity` em falha) com os seletores Turbo Stream esperados.
2. **Auditoria de Estilo de Código:**
   - Execução do linter oficial:
     ```bash
     bundle exec rubocop
     ```
3. **Validação Visual Manual / Responsiva:**
   - Teste em tema Claro (*Light Mode*) e Escuro (*Dark Mode*).
   - Teste em Viewport Desktop (1440px / 1920px), Tablet (768px–1024px) e Mobile (375px / 414px).
   - Verificação do alinhamento milimétrico dos 4 componentes do Header.
   - Verificação da abertura e fechamento suave do Drawer e funcionamento do FAB Mobile.

---

## 8. Matriz de Skills & Orquestração de Agentes

### 8.1 Durante a Implementação:
* `GEMINI.md`: Aplicação estrita dos padrões de engenharia (Hotwire, Controllers enxutos, Tailwind CSS).
* `sqr-plan`: Decomposição atômica das etapas de implementação em camadas (Stimulus Drawer -> Redesign do Header -> Ajuste do Dashboard Grid & FAB -> Integração Turbo Stream).

### 8.2 Pós-Implementação:
* `bundle exec rspec`: Verificação de 100% da suíte de testes verdes sem regressões.
* `bundle exec rubocop`: Verificação estrita de conformidade com as diretrizes do Rails 8 Omakase.
* `sqr-code-review`: Disparo em paralelo dos dois subagentes especializados (Arquiteto e Bug Hunter) sobre o `git diff` antes de consolidar o Pull Request.

---

## 9. Hand-off para Planejamento

- [x] Especificação formal elaborada com base nas diretrizes do projeto e no alinhamento da entrevista.
- [ ] Confirmação / Aceite do usuário.
- [ ] Próximo passo: Iniciar a fase de **Planejamento (`sqr-plan`)**.
