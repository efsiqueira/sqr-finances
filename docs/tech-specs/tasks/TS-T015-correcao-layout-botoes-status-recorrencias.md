# Especificação Técnica: TS-T015 - Correção de Layout dos Botões de Ação e Status nas Recorrências

- **ID da Tarefa:** `TS-T015-correcao-layout-botoes-status-recorrencias`
- **Tipo:** Bugfix (Correção de Defeito de UI/Layout)
- **Status:** Especificado (Aguardando Planejamento)
- **Data de Criação:** 2026-11-09
- **Severidade:** Baixa (Usabilidade / Layout)
- **Origem / Referência Externa:** Artia [#34027380](https://app.artia.com/a/6797073/f/6797078/activities/34027380) (*"Botão editar fora do padrão"*)

---

## 1. Descrição do Problema

### 1.1 Comportamento Atual (Com Defeito)
1. **Largura desproporcional do botão "Editar":** Na tela de **Recorrências** (`/recurrences`), nos cards individuais de recorrência (`app/views/recurrences/_recurrence.html.erb`), o botão de ação "Editar" expande-se ocupando quase todo o espaço horizontal residual no layout desktop (`sm:`), desbalanceando visualmente a barra de ações em relação aos botões "Pausar" / "Reativar" e "Excluir".
2. **Desalinhamento da Tag de Status:** A badge indicando o status da recorrência (*"Ativa"* ou *"Pausada"*) encontra-se desalinhada verticalmente em relação à badge interativa de tipo (*"Receita"* ou *"Despesa"*), gerando quebra visual na linha de cabeçalho do card.
3. **Scroll Indesejado na Box ao Abrir Dropdown de Frequência:** O container da lista de recorrências em `app/views/recurrences/index.html.erb` possuía classes de scroll interno (`overflow-y-auto max-h-[...]`). Ao abrir o dropdown flutuante de frequência, o container interpretava a expansão vertical do menu absoluto como overflow interno, criando scrollbars indesejadas na "box das recorrências cadastradas".

### 1.2 Comportamento Esperado (Correto)
1. **Ações Simétricas no Desktop e Mobile:**
   - No breakpoint desktop (`sm:` e superior), o botão "Editar" deve ter largura proporcional e automática (`sm:w-auto`), alinhando-se harmonicamente à direita junto aos botões "Pausar" / "Reativar" e "Excluir".
   - No breakpoint mobile (< 640px), as três ações devem continuar preenchendo o grid simétrico de 3 colunas (`grid-cols-3 gap-2`).
2. **Alinhamento e Harmonia das Badges:**
   - A tag de status (*"Ativa"* / *"Pausada"*) deve alinhar-se perfeitamente no centro vertical com o componente de tipo (*"Receita"* / *"Despesa"*), com alturas, paddings e fontes coesos em temas claro (*light*) e escuro (*dark*).
3. **Sem Scrollbars ao Abrir Menus Flutuantes:**
   - A box de recorrências cadastradas não deve possuir restrição artificial de scroll interno (`overflow-y-auto`), permitindo que menus de frequência e pagamento flutuem livremente (`z-50 shadow-xl`) sem provocar scrollbars internas.

### 1.3 Passos para Reproduzir
1. Autenticar no Sqr Finance com um usuário contendo recorrências cadastradas.
2. Acessar a rota de Recorrências (`/recurrences`).
3. Em uma resolução desktop (largura $\ge 640\text{px}$), inspecionar qualquer card de recorrência na listagem.
4. Notar que o botão "Editar" consome a largura total restante do container flexível.
5. Notar que, na primeira linha do card, a badge de status está ligeiramente acima ou abaixo da baseline da badge de tipo.

---

## 2. Diagnóstico & Causa Raiz Provável

* **Arquivo impactado:**
  - `app/views/recurrences/_recurrence.html.erb`

* **Causa Raiz 1 (Botão "Editar"):**
  - Na barra de ações (linhas 220–241):
    ```erb
    <div class="grid grid-cols-3 gap-2 sm:flex sm:justify-end sm:gap-1.5 pt-0.5">
      <%= button_to toggle_active_recurrence_path(recurrence), ..., form_class: "w-full sm:w-auto", class: "w-full sm:min-w-[76px] ..." %>
      <%= link_to edit_recurrence_path(recurrence), ..., class: "w-full sm:min-w-[58px] ..." %>
      <%= button_to recurrence_path(recurrence), ..., form_class: "w-full sm:w-auto", class: "w-full sm:min-w-[68px] ..." %>
    </div>
    ```
  - Enquanto os helpers `button_to` envolvem os botões em tags `<form class="w-full sm:w-auto">`, o helper `link_to` gera uma tag direta `<a>` com `w-full` sem a declaração `sm:w-auto`. Como o container adota `sm:flex`, o elemento com `w-full` expande-se por todo o espaço disponível, causando a anomalia visual.

* **Causa Raiz 2 (Badge de Status):**
  - O container de tags utiliza `<div class="flex flex-wrap items-center gap-1.5">`. A badge de tipo é encapsulada em um `<div class="relative inline-block" data-controller="inline-badge">` com botão contendo `border`, enquanto a badge de status é um `span` direto sem borda ou com alinhamento interno que destoa da altura efetiva da primeira badge.

* **Causa Raiz 3 (Scroll na Box de Recorrências):**
  - Em `app/views/recurrences/index.html.erb` (linha 69), a lista estava envolvida por um container com `overflow-y-auto` e altura máxima pré-fixada. Ao abrir o menu absoluto de frequência (`inline-badge`), o navegador recalculava a área de scroll (`scrollHeight`) expandindo o limite inferior, gerando scrollbars internas espúrias dentro da box de recorrências cadastradas.

---

## 3. Critérios de Aceite para a Correção

- [ ] **CA-01 (Botão Editar no Desktop):** A classe `sm:w-auto` é aplicada ao elemento `link_to` de edição em `_recurrence.html.erb`, garantindo que no breakpoint `sm:` sua largura acompanhe seu conteúdo/min-width, sem expandir desproporcionalmente.
- [ ] **CA-02 (Simetria Mobile Preservada):** No layout mobile (< 640px), as três ações ("Pausar/Reativar", "Editar" e "Excluir") mantêm distribuição 100% simétrica em 3 colunas (`grid-cols-3`).
- [ ] **CA-03 (Alinhamento de Badges):** A badge de status ("Ativa" ou "Pausada") e o seletor de tipo compartilham alinhamento vertical e centragem precisos (`items-center`), com compatibilidade visual em dark e light mode.
- [ ] **CA-04 (Escopo Estrito de Frontend):** Nenhuma alteração estrutural em models, controllers, rotas, workers ou banco de dados.
- [ ] **CA-05 (Conformidade e Regressão):** Suíte de testes automatizados (`bundle exec rspec`) passa sem falhas e o código respeita os padrões de estilo (`bundle exec rubocop`).
- [ ] **CA-06 (Zero Scrollbars na Box ao Abrir Dropdowns):** A box de recorrências cadastradas em `index.html.erb` não deve conter `overflow-y-auto`, garantindo que a abertura de dropdowns de frequência/pagamento flutue sem criar scrolls internos.

---

## 4. Edge Cases e Escopo Negativo

### 4.1 Edge Cases Analisados
* **Responsividade Extrema (Mobile 320px–375px):** Garantir que os textos dos três botões não quebrem feio em resoluções mobile reduzidas.
* **Status Ativa vs. Pausada:** A badge ativa possui indicador pulsante (`animate-pulse`); a badge pausada possui ponto estático. Ambas devem manter idêntico alinhamento vertical.
* **Títulos Longos na Recorrência:** A primeira linha do card utiliza `flex items-start justify-between gap-3`, permitindo que o título quebre suavemente sem colidir com o valor monetário.

### 4.2 Escopo Negativo (O que NÃO será feito)
* Não serão alteradas outras telas (ex: listagem de transações ou formulários modais).
* Não haverá migrations ou alterações de schema no PostgreSQL.
* Não serão modificadas regras de negócio de recorrências no backend.

---

## 5. Estratégia de Testes de Regressão

* **Request Specs:**
  - Em `spec/requests/recurrences_spec.rb`, assegurar asserções sobre a renderização correta das classes CSS e elementos no partial `_recurrence.html.erb`.
* **Verificação Visual / HTML:**
  - Garantir a presença da classe `sm:w-auto` no link de edição e a integridade dos wrappers das badges.
* **Linters & Qualidade:**
  - Execução de `bundle exec rubocop` para assegurar conformidade com `rubocop-rails-omakase`.

---

## 6. Matriz de Skills & Orquestração de Agentes

### 6.1 Durante a Implementação:
- Diretrizes mandatórias: `GEMINI.md`
- Subagent `self` para aplicação dos ajustes em `app/views/recurrences/_recurrence.html.erb` e validação nos specs

### 6.2 Pós-Implementação:
- Execução de testes: `bundle exec rspec spec/requests/recurrences_spec.rb`
- Análise estática: `bundle exec rubocop`
- Gate de qualidade: `sqr-code-review` (disparo em paralelo dos revisores de arquitetura e bug hunter antes do PR)

---

## 7. Hand-off para Planejamento

- [x] Especificação técnica e causa raiz detalhadas a partir da atividade Artia #34027380.
- [x] Respostas da entrevista incorporadas e alinhadas.
- [ ] Aguardando aprovação formal do usuário para acionar a fase de **Planejamento (`sqr-plan`)**.
