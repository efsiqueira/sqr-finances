# Reteste de QA: TS-004 (Artia 34311734) em `eb1c6e3`

**Veredito: APROVADO.** Nenhum bug bloqueante. Ambiente Docker isolado, com banco e portas próprios.

| Item | Resultado | Cobertura |
|------|-----------|-----------|
| BUG-1: subtítulo em 1440px ou mais (`707d566`) | Corrigido | 26 combinações (`pt-BR` e `en`; dia, mês, ano, personalizado) em 360, 390, 768, 1024, 1280, 1439, 1440 e 1920px: 0 estouros, 0 sobreposições, 0 rolagem horizontal; bloco, abas e altura do texto iguais entre períodos |
| "Selecionar todas" de 768 a 1920px (`eb1c6e3`) | Passou | Um só controle visível em 768, 1023, 1024, 1280, 1439, 1440 e 1920px: marca 25 de 25, estado parcial com 24, desmarca, "Limpar seleção" zera; seleção mantida de 768 para 1440px |
| Abaixo de 768px | Sem regressão | Oculto em 360, 390 e 767px; na base `f4cc344` o cabeçalho também era `hidden md:block` |
| Suíte | Passou | `rspec`: 672 exemplos, 0 falhas; `rubocop`: 135 arquivos, sem ofensas |

A seleção vale para a página atual (25 registros), como antes.

**Observação (não bloqueia):** a nova linha "Selecionar todas" não depende de haver registros (`app/views/transactions/_list.html.erb`), então tende a aparecer também com o extrato vazio. Visto no código, não testado na tela.

**Não coberto:** navegadores além do Chromium e aparelhos físicos (larguras simuladas). Drawers e demais critérios não foram retestados; valem os resultados de `c797ce5` abaixo.

---

# QA: layout estável do Dashboard (TS-004, Artia 34311734) em `c797ce5`

**Veredito: REPROVADO** (1 bug bloqueante). Base de comparação: `f4cc344`. Ambiente Docker isolado, com banco e portas próprios.

## BUG-1 (bloqueante, CA-03/CA-05): texto do cabeçalho invade o seletor de período em 1440px ou mais

**Passos**
1. Usuário com 3 recorrências ativas, `pt-BR`, janela de 1440px (a coluna do título segue fixa em 18rem em 1920px).
2. Abrir `/dashboard?period=day&date=2026-09-28&locale=pt-BR`, ou um intervalo personalizado 01/09/2026 a 28/09/2026.

**Esperado:** o texto abaixo de "Visão Geral" fica dentro do bloco de largura fixa, inteiro e sem sobrepor controles.

**Atual:** "N contas automáticas ativas" estoura o bloco em até 44px e passa por baixo das abas. Sobreposição em 5 de 26 combinações testadas a 1440px (até 32px no personalizado; 8px em 28/09/2026; 10px em 24/12/2026). Em `en` estoura 9px, sem atingir as abas. Mais recorrências (10+) tendem a piorar.

**Arquivo suspeito:** `app/views/dashboard/index.html.erb`: `<p class="flex flex-col lg:flex-row ...">` com dois `span.whitespace-nowrap` dentro de `min-[90rem]:grid-cols-[18rem_...]`. Sugestão: manter duas linhas também em 1440px ou mais, ou alargar a coluna.

## Critérios de aceite

| CA | Resultado | Cobertura |
|----|-----------|-----------|
| 01 | Passou | Dia, Mês, Ano e Personalizado em 360, 390, 639, 640, 768, 1024, 1280, 1439, 1440 e 1920px: nenhuma diferença acima de 1px |
| 02 | Passou | 12 meses, ano e personalizado em 390, 768, 1280 e 1440px, `pt-BR` e `en` |
| 03 | **Falhou** | BUG-1 |
| 04 | Passou | Espaço do "Hoje" estável |
| 05 | **Falhou** | BUG-1; ver também observação sobre totais muito altos |
| 06 | Passou | Cards com mesmo topo, x e largura |
| 07 | Passou | Criar, editar e perfil a 1280px: 0px de deslocamento; fundo não rola |
| 08 | Passou | 0px de deslocamento horizontal |
| 09 | Passou | Sem faixa clara à direita do fundo, nos temas claro e escuro |
| 10 | Passou, parcial | Dashboard: criar (Esc e envio) e editar (Esc e clique no fundo). Recorrências: Esc, clique no fundo e envio. Planos: Esc e clique no fundo; envio da troca de plano não executado |
| 11 | Passou | `rspec`: 670 exemplos, 0 falhas; `rubocop`: 135 arquivos, sem ofensas |

Popover "Personalizado": dentro da tela em todas as larguras testadas.

## Observações (não bloqueiam)

- Totais de dezenas de milhões: 26px de rolagem horizontal em 1024px (confirma o aviso do Frontend); em 360px o terceiro card estoura 8px por dentro, como na base. A base era pior (98, 392 e 160px em 640, 768 e 1024px).
- Em 1024px os rótulos "Entradas" e "Saídas" dos cards somem ou ficam cortados mesmo com valores comuns. Igual na base, fora do escopo da TS-004.
- Extrato: vira tabela só quando o card tem 912px ou mais (1280px de janela ou mais); abaixo disso usa cartões, sem estouro. A base estourava em 768 e 1024px.

## Não coberto

Navegadores além do Chromium, aparelhos físicos e troca de plano de ponta a ponta.

---

# Reteste de QA: PR-2 em `014cf67`

- **Veredito:** APROVADO (nenhum bloqueio; 2 observações baixas)
- **Data:** 2026-12-23
- **Ambiente:** cópia temporária, porta 3031, banco próprio. Porta 3002 não foi tocada.

| Verificação | Resultado |
| :--- | :--- |
| `rspec`, `rubocop`, `brakeman`, `importmap audit` | PASS (655 exemplos, 0 falhas; 133 arquivos sem ofensas; 0 alertas; sem vulnerabilidades) |
| Data no histórico | PASS: `20/12/2026 · 11:05` (pt-BR) e `12/20/2026 · 11:05` (en) |
| Envio em andamento, 1440 e 390 | PASS: spinner; Confirmar, Cancelar e × travados; Cancelar, ×, Esc e fundo não fecham; 1 único envio |
| Fim do envio | PASS: painel fecha, plano atualizado, foco no título "Planos" |
| Conflito 422, 1440 e 390 | PASS: foco no alerta, botões liberados, Tab segue no painel |
| Falha de rede (1440) | PASS: botões liberados, foco em "Confirmar troca", Esc volta ao botão de origem |

**Nota:** o navegador de teste atrasa os quadros; o foco foi medido simulando quadros de 16 ms. Spinner e travamento foram testados segurando a resposta no navegador. Não há teste automatizado de navegador no projeto.

## Observações baixas (não bloqueiam)
- **Esc após conflito 422:** abrir revisão, mudar o plano em outra sessão, confirmar, apertar Esc. Esperado: foco num controle útil. Atual: foco em `body` (o botão de origem foi substituído). Suspeito: `drawer_controller.js`, `restoreFocus`.
- **Falha de rede sem aviso:** com o envio falhando por rede, o painel só volta ao estado inicial, sem mensagem de erro. Suspeito: `drawer_controller.js`, `handleSubmitEnd`.

---

# Reteste de QA: PR-2 em `5b9637a` (BUG-01 a BUG-05)

- **Veredito:** APROVADO (2 resíduos baixos, não bloqueiam)
- **Data:** 2026-12-23
- **Ambiente:** cópia temporária, porta 3028, banco próprio. Porta 3002 não foi tocada.

## Evidências

| Verificação | Resultado |
| :--- | :--- |
| `rspec` | PASS (652 exemplos, 0 falhas) |
| `rubocop`, `brakeman`, `importmap audit` | PASS (133 arquivos sem ofensas; 0 alertas; sem vulnerabilidades) |
| BUG-01 foco no painel | **Corrigido**: foco entra em "Fechar", Tab e Shift+Tab ficam presos, Escape devolve ao botão de origem |
| BUG-02 foco após confirmar | **Corrigido**: foco vai para o título "Planos" e o Tab segue para os cartões (ver nota) |
| BUG-03 fundo após conflito 422 | **Corrigido**: cartão atual, grade, comparação, histórico e selo da conta atualizados, sem IDs duplicados |
| BUG-04 telas 360/390/768/1024 | **Corrigido**: sem sobreposição nem rolagem horizontal; CTAs centralizados (em 1024, o de Enterprise usa 2 linhas) |
| BUG-05 fechar / texto do conflito | **Corrigido**: 44x44 no celular; título e texto diferentes, em PT e EN |

**Nota (BUG-02):** o navegador de teste atrasa cada quadro em cerca de 1 s; o foco foi validado simulando quadros de 16 ms. A correção depende de a tela atualizar em menos de 280 ms.

**Cobertura:** specs cobrem atualização do fundo no 422, mensagens PT/EN e o atributo de retorno do foco. Foco no navegador e layout não têm teste automatizado (o projeto não tem testes de sistema).

## Resíduos

- **[Baixa, Frontend] Foco após conflito 422:** abrir a revisão, mudar o plano em outra sessão e confirmar. Esperado: foco continua no painel e Escape volta à página num controle útil. Atual: foco cai em `body` nos dois momentos (Tab recupera o painel). Suspeito: `app/javascript/controllers/drawer_controller.js` (atualização por stream não passa por `handleFrameLoad`).
- **[Baixa, Frontend] Envio sem indicador giratório:** o botão só troca o texto para "Aplicando troca..." (verificado no código). Suspeito: `app/views/plans/_review_drawer.html.erb`.

---

# QA — PR-2: self-service de planos (`/plans`), TS-003

**Veredito: REPROVADO** (1 bug alto de acessibilidade e 3 médios).
**Branch/commit:** `feat/plans-self-service-ui` @ `95a5077` (1 commit sobre `origin/master` 4456c78).
Ambiente isolado: banco próprio, porta 3028.

## Evidências
| Verificação | Resultado |
|---|---|
| RSpec | 650 exemplos, 0 falhas |
| RuboCop / Brakeman / importmap audit / Tailwind build | sem ofensas, sem alertas, sem vulnerabilidades, build OK |
| Sondas de request (temporárias, não commitadas) | anônimo 302; chave inexistente/inativa 404; `user_id` ignorado; `expected_from_plan_id` inválido 422 |
| Paridade i18n pt-BR/en | nenhuma chave de app faltando |
| E2E no navegador | upgrade, downgrade, reabertura, Cancelar, Escape, backdrop, conflito, noop, personalizado, fora da grade, menu mobile, link no perfil |
| Larguras / temas / idiomas | 360, 390, 768, 1024, 1440; claro e escuro; PT e EN (por amostragem, não a matriz completa); sem rolagem horizontal |

## Matriz de critérios
| Critério | Status |
|---|---|
| Plano atual, grade, comparação, histórico (só da própria conta) | ✓ |
| Revisão antes de confirmar, sem cobrança, avisos de downgrade e personalização | ✓ |
| Troca atualiza card, grade, badges, histórico e toast | ✓ |
| Conflito e mesmo plano não geram log indevido | ✓ (ver BUG-03) |
| Gestão de foco do drawer | ✗ BUG-01, BUG-02 |
| Layout responsivo | ✗ BUG-04 |

## Bugs
### BUG-01 [Alta — Frontend] Foco não entra no drawer de revisão e não fica preso nele
- Passos: `/plans`, abrir "Fazer upgrade para Pro" pelo teclado/clique; pressionar Tab várias vezes.
- Esperado: foco vai para o diálogo e circula dentro dele.
- Atual: foco fica no link de origem; Tab percorre a página atrás do diálogo (ex.: "Dashboard" da sidebar). Escape e Cancelar devolvem o foco corretamente.
- Suspeitos: `app/javascript/controllers/drawer_controller.js` (`handleFrameLoad` só foca input; a revisão não tem), `app/views/shared/ui/_drawer.html.erb`.

### BUG-02 [Média — Frontend] Foco se perde após confirmar a troca
- Passos: confirmar uma troca.
- Esperado: foco volta a um elemento útil (card atual ou novo botão).
- Atual: foco em `body`, porque o botão acionador é substituído pelo Turbo Stream.
- Suspeitos: `drawer_controller.js`, `app/views/subscriptions/update.turbo_stream.erb`.

### BUG-03 [Média — Backend/Frontend] Após conflito (422) a página de fundo fica desatualizada
- Passos: abrir revisão Gratuito → Pro; mudar o plano para Enterprise por fora; Confirmar; Cancelar.
- Esperado: card, grade e badges mostram Enterprise.
- Atual: seguem em Gratuito e oferecem "Fazer upgrade para Enterprise", que abre "Enterprise → Enterprise / Nenhuma alteração". Confirmar resulta em "Nada mudou" e só então a página atualiza.
- Suspeito: `app/controllers/subscriptions_controller.rb` (ramo de conflito atualiza só o frame).

### BUG-04 [Média — Frontend] Quebras de layout
- 360/390px: "Recursos incluídos" e "Valor cadastrado" (EN "Included features"/"Listed price") encostam/sobrepõem no card atual (`_current_plan_card.html.erb`, `grid-cols-3` + `whitespace-nowrap`).
- 1024px: CTAs "Mudar para Gratuito" e "Fazer upgrade para Enterprise" quebram em 2 linhas, alinhados à esquerda dentro do botão.
- 768px: título/descrição do Enterprise espremidos numa coluna estreita (`_plan_cards.html.erb`; a sidebar aqui é larga, o protótipo 13 usa recolhida).

### BUG-05 [Baixa — Frontend] Divergências de spec
- Botão fechar do drawer com 36×36px (spec: alvo ≥ 44px no mobile).
- Envio mostra só o texto "Aplicando troca...", sem spinner (verificado no código, não visualmente).
- Aviso de conflito repete a mesma frase no título e no corpo; o protótipo 04 explica que os dados foram atualizados.

## Observações
- Em EN o preço aparece como "$ 29.90" embora seja em reais; é o formato de moeda já usado no app inteiro em EN.
- Itens do menu de conta têm 36px de altura (padrão anterior do menu).
- Mudanças de plano feitas pelo admin ainda não entram no histórico (PEND-01, escopo do PR-3).

---

# Relatório de QA: PR-3, admin com impacto/histórico e reconciliação PEND-01

- **Veredito:** APROVADO (BUG-01 corrigido em `b4b37ab`, ver Reteste)
- **Branch / Commit:** `feat/admin-plan-change-impact-history`; navegação e migration em `4747819` (base `4456c78` = `origin/master`), suíte e conflitos reconferidos em `95b073f`
- **Data:** 2026-12-23
- **Ambiente:** worktree e contêineres temporários, porta 3028, bancos próprios. Porta 3002 não foi tocada.

## Reteste em `b4b37ab`

- BUG-01 **corrigido**: no navegador, nenhum selo ao carregar; ao alternar entre os planos ele aparece só no selecionado e diferente do atual; mantido após o erro 422 e ausente na 2ª abertura.
- `rspec`: 639 exemplos, 0 falhas; `rubocop`: 129 arquivos sem ofensas.

## Evidências

| Verificação | Comando / Ambiente | Resultado |
| :--- | :--- | :--- |
| Suíte, lint, segurança (`95b073f`) | `rspec`, `rubocop`, `brakeman`, `importmap audit` (este em `4747819`) | PASS (639 exemplos, 0 falhas; 129 arquivos sem ofensas; 0 alertas) |
| Migration com dados divergentes | upgrade, downgrade, consistente, cancelada, `past_due`, personalizado | PASS (só divergentes reconciliados, 4 logs `system`) |
| Migration repetida e rollback | `db:migrate:redo`, rollback + nova subida | PASS (sem duplicar logs; `down` não reverte dados, documentado) |
| Admin no navegador | filtro, prévia, motivo vazio/espaços/501, troca válida, 2ª abertura, histórico, conflito, plano inválido, personalizar, restaurar | PASS, exceto BUG-01 |
| Permissões | anônimo e não-admin em GET/PATCH | PASS (404, specs existentes) |
| Telas | 1440, 768, 390, 360; claro/escuro; PT-BR/EN | PASS (sem rolagem horizontal da página; paridade de chaves i18n) |
| Protótipos | `12-mobile-admin` | Diverge só no BUG-01 |

## Bugs

### BUG-01 [Média, Frontend] Selo "Novo plano" aparece em todos os planos não atuais
- **Passos:** abrir `/admin/users/:id` de um usuário Pro, sem selecionar nada (ou selecionar Gratuito).
- **Esperado:** selo só no plano selecionado e diferente do atual (protótipos).
- **Atual:** Gratuito e Enterprise mostram o selo ao mesmo tempo; o elemento tem `hidden`, mas o `display` calculado é `flex`.
- **Suspeito:** `app/views/admin/users/_plan_management.html.erb` (`class="<%= is_selected ? '' : 'hidden' %> inline-flex ..."`, `hidden` perde para `inline-flex`).

### Corrigido durante o QA
- Envio desatualizado em `4747819` (usuário já tinha mudado para o plano escolhido) devolvia sucesso e regravava as personalizações antigas, sem log. Em `95b073f` responde 422, inclusive ao restaurar recursos, sem gravar nada.

## Observações (não bloqueiam)
- A migration não trata `users.plan_id` nulo (equivale a Gratuito) com assinatura paga, nem usuário sem assinatura.
- No admin, reenviar o mesmo plano não passa pela reconciliação do serviço (assinatura divergente continua divergente).
- Personalizações marcadas junto com troca de plano são descartadas sem aviso específico.
- Filtro selecionado não tem `aria-current`.
- Em 768 as abas do topo do admin ganham rolagem horizontal (arquivo fora deste PR).

---

# Relatório de QA: PR-1, fundação de billing e gateway manual (TS-003)

- **Veredito:** APROVADO (com 1 pendência obrigatória para o PR-3)
- **Branch / Principal verificada:** `feat/billing-foundation-manual-gateway` (`dd0732c`) sobre `origin/master` (`4e2190a`)
- **Data:** 2026-12-23
- **Ambiente:** worktree e contêineres temporários (Postgres e Redis próprios). Porta 3002 não foi tocada.

## 1. Evidências

| Verificação | Comando / Ambiente | Resultado |
| :--- | :--- | :--- |
| Suíte / lint / build / segurança | `rspec`, `rubocop`, `tailwindcss:build`, `brakeman`, `importmap audit` | PASS (627 exemplos, 0 falhas; 127 arquivos sem ofensas; 0 alertas) |
| Migração com usuários antigos | schema de `4e2190a` + 5 usuários (free, pro com `custom_features`, enterprise, admin, sem plano) | PASS (1 assinatura `active`/`manual` por usuário, data = `created_at`, `custom_features` preservado) |
| Rollback e nova migração | `db:rollback` + `db:migrate` | PASS (colunas e índices idênticos ao anterior; usuários preservados) |
| Seeds repetidas | `db:seed` 3 vezes | PASS (3 planos, 5 usuários, 5 assinaturas, sem duplicação) |
| Concorrência | 12 threads com conexões reais, 6 cenários | PASS (1 `ok` para o mesmo destino; demais `conflict`/`noop`; cadeia do histórico íntegra) |
| Regras do serviço e atomicidade | ator errado, sem motivo, 501 caracteres, plano inativo, falha na gravação do log | PASS (recusas corretas; rollback completo) |
| Regressão do admin | navegador real: trocar plano, personalizar, restaurar/trocar, promover, busca, filtro, 2ª abertura | PASS (sem 4xx/5xx) |
| Contraste do selo de plano | navegador, claro e escuro | PASS (6,28 a 6,61 no claro; 8,55 a 9,52 no escuro) |
| Auditoria visual Penpot | sem tela nova neste PR | N/A |

## 2. Matriz de critérios da fundação

| Critério | Status | Evidência |
| :--- | :--- | :--- |
| Troca de plano pelo serviço | PASS | `Billing::ChangePlanService` atualiza assinatura, `users.plan_id` e log |
| Uma assinatura ativa por usuário | PASS | `insert_all!` duplicado gera `RecordNotUnique` |
| Histórico imutável | PASS (no model) | `update`, `update_column` e `destroy` bloqueados; ver observação 1 |
| Limpeza de `custom_features` | PASS | limpo na troca, preservado em `noop`, snapshot em `metadata` |
| Backfill, seeds e rollback | PASS | seção 1 |
| Admin atual sem regressão | PASS, com pendência | ver PEND-01 |

## 3. Pendência para o PR-3

### PEND-01 [Média, Backend]: admin atual deixa a assinatura desatualizada
- **Passos:** 1. Em `/admin/users/:id`, trocar um usuário Gratuito para Enterprise e salvar. 2. Consultar `user.active_subscription.plan` e `user.plan_change_logs`.
- **Esperado:** assinatura em Enterprise e registro no histórico.
- **Atual:** `users.plan_id` = Enterprise, assinatura continua `free`, 0 logs. Chamar o serviço para o mesmo plano retorna `noop` e não corrige.
- **Arquivos:** `app/controllers/admin/users_controller.rb` (`update`), `app/services/billing/change_plan_service.rb`.
- **Por que não bloqueia o PR-1:** o controller admin está fora do escopo deste PR (TS-003, PR-3) e nada lê `subscriptions.plan_id` ainda.
- **O que o PR-3 precisa fazer:** usar o serviço no admin e reconciliar assinaturas já divergentes (migração de dados). Evitar deixar o PR-1 em produção por muito tempo sem o PR-3.

## 4. Observações não bloqueantes
1. O histórico é imutável só no model: `delete` e `update_all` ainda alteram registros (não há trava no banco).
2. Excluir um usuário apaga o histórico dele; excluir um admin zera o `changed_by_id` (conforme TS-003).
3. Usuário legado sem `plan_id` ganha assinatura `free`, mas `users.plan_id` continua vazio (o app assume `free`).
4. `db:seed` volta a marcar como ativo um plano que tenha sido desativado.
5. `db/schema.rb` versionado difere só na formatação de 3 constraints do que o `postgres:16-alpine` local gera.

---

# Relatório de QA — Modernização UI/UX (`PRD-002` / `TS-002` / `UI-SPEC-002`)

- **Veredito Final:** **APROVADO** *(Revalidação pós-correção de `BUG-01` e `BUG-02`)*
- **Data:** 2026-12-22
- **Responsável:** Tester / QA (SDET Sênior)
- **Task Artia:** `34307238` — *[QA] Validação E2E, Responsividade (Desktop/Mobile), Light/Dark, i18n, WCAG AA e Regressão RSpec* (Épico `6859370`)
- **Branch / Commits Validados:** `feat/ui-ux-modernization-prd-002` (`aeb0d51`, `08d2744`, `b6245c6`, `e6acad9`, `7ff494e`)

---

## 1. Resumo Executivo

A implementação da modernização de UI/UX cumpre integralmente os critérios de aceite do `PRD-002`, `UI-SPEC-002`, `TS-002` e `docs/api-contract.md` (Design System Light/Dark sem clichês de IA, header `h-9` harmonizado, toolbar temporal + popover `Personalizado`, Floating Sheet Desktop e Bottom Sheet Mobile + FAB, validação HTTP `422`, extrato Single-DOM Grid sem scroll duplo no desktop e sem overflow horizontal no mobile `360px`–`390px`, Smart Flip na última linha, paridade PT-BR/EN e painel Admin de 7 colunas).

Na rodada inicial (commit `e6acad9`), a entrega foi reprovada por `BUG-01` (quebra do layout flex do Drawer na 2ª abertura após Turbo Stream `replace`) e `BUG-02` (violação WAI-ARIA `aria-hidden` com foco retido ao fechar o Drawer). Após as correções aplicadas no commit `7ff494e`, ambos os bugs foram **revalidados com sucesso** tanto na suíte automatizada RSpec quanto em navegador real (Desktop `1440x900` e Mobile `360x640`). A entrega está **APROVADA**.

---

## 2. Evidências de Execução Automatizada e E2E (Revalidação Pós-`7ff494e`)

| Verificação | Comando / Ambiente | Resultado |
|---|---|---|
| **Build Tailwind CSS v4** | `bundle exec rails tailwindcss:build` | **PASS** (`tailwindcss v4.3.3`, concluído em `130ms`, 0 erros) |
| **Suíte RSpec Completa (Baseline + Specs QA)** | `bundle exec rspec` | **PASS** (**473 exemplos, 0 falhas, 0 pendentes** — 3 guards de regressão de `BUG-01` verdes) |
| **Linting RuboCop** | `bundle exec rubocop` | **PASS** (`100 files inspected, no offenses detected`) |
| **Paridade i18n (`pt-BR` ↔ `en`)** | Script Ruby comparando `config/locales/*.yml` | **PASS** (0 chaves faltantes de aplicação) |
| **Auditoria Estática Anti-IA** | `grep` em `app/views/` (`bg-gradient-`, `animate-pulse`, `text-[9..11]px`, `max-h-[calc(100vh`, `colspan="6"`) | **PASS** (0 ocorrências em código de produção) |
| **E2E Browser Real — Desktop (`1440x900`)** | Puma local + Chromium (`openbot_browser`) | **PASS** (`BUG-01` e `BUG-02` corrigidos; 2ª abertura pós-`PATCH` com `gapFooterToPanelBottom: 1px`; 0 alertas WAI-ARIA) |
| **E2E Browser Real — Mobile (`360x640` e `390x844`)** | Puma local + Chromium (`openbot_browser`) | **PASS** (`BUG-01` e `BUG-02` corrigidos; 2ª abertura pós-`POST` e pós-`PATCH` em `/recurrences` com `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`) |

---

## 3. Matriz de Critérios de Aceite (`PRD-002` / `UI-SPEC-002`)

| Critério | Status | Evidência Observada |
|---|---|---|
| **US-01:** Tokens Light/Dark (`Ice Slate` / `Obsidian Azure`), sem gradientes / `animate-pulse` | **APROVADO** | Light (`#F4F7FB`, `#164EC4`, `#0F172A`) e Dark (`#090E17`, `#5390FF`, `#F1F5F9`) validados em runtime via `getComputedStyle`. Zero gradientes/pulse. |
| **US-02:** Header `h-9` (`36px`) alinhado (logado e deslogado) + Menu de Conta + Bottom Bar `>= 44px` | **APROVADO** | `themeBtnHeight: 36px`, `accountBtnHeight: 36px`; `/login` controles `h-9`; Bottom Bar com alvos `>= 44x44px` e `safe-area-bottom`. |
| **US-03:** Toolbar Temporal + Popover `Personalizado` sob demanda + `< >` + `Hoje` | **APROVADO** | Popover oculto por padrão, abre ao clicar com `start_date`/`end_date`, fecha com `Escape`; limite de 365 dias validado via RSpec. |
| **US-04:** Hierarquia de KPIs + Gráficos responsivos (Donut com legenda externa) + sincronia Dark/Light | **APROVADO** | 4 cards com `tabular-nums`, Saldo Acumulado em destaque, canvas Donut isolado (`h-48 sm:h-52`) e `chart_controller.js` lendo tokens CSS. |
| **US-05:** Floating Sheet Desktop (`456px`, `16px` offset, `24px` radius, backdrop `fixed inset-0`) + Bottom Sheet Mobile (`28px` topo) + FAB + `422` | **APROVADO** | 1ª e 2ª aberturas pós-`PATCH /transactions/:id` preservam `flex flex-col flex-1 min-h-0` (`panelWidth: 456px`, `panelTop: 16px`, `panelBottom: 884px`, `footerBottom: 883px`, `gap: 1px`). Fechamento devolve foco ao gatilho antes de `aria-hidden="true"` com 0 avisos no console. |
| **US-06:** Recorrências Full-Width + Drawer / Bottom Sheet Unificado + FAB Mobile | **APROVADO** | Lista full-width sem overflow em `360px`. 2ª abertura do Bottom Sheet pós-`POST /recurrences` e pós-`PATCH /recurrences/:id` em `360x640` preserva `flex flex-col flex-1 min-h-0` (`panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`). |
| **US-07:** Extrato Single-DOM Grid sem scroll duplo desktop, cards mobile sem scroll horizontal, filtros colapsáveis e Smart Flip | **APROVADO** | `tbodyOverflowY: visible`, `tbodyMaxHeight: none`; zero overflow horizontal em `390px` e `360px`; filtros mobile colapsam/expandem com `aria-expanded`; Smart Flip na última linha aplicou `bottom-full` mantendo menu 100% dentro da viewport. |
| **US-08:** Auth (`/login`, `/signup`), Modal de Perfil e Admin (7 colunas + `colspan="7"` + i18n) | **APROVADO** | Inputs `16px` no mobile em Login, Cadastro, Perfil e Drawers; Admin com 7 colunas, `colspan="7"` no vazio e sem acento roxo. |
| **i18n PT-BR ↔ EN** | **APROVADO** | Alternância via Menu de Conta atualiza `html[lang="en"]`, textos e moeda (`R$` ↔ `$`) sem `translation missing`. |

---

## 4. Histórico de Bugs e Revalidação

### BUG-01 [RESOLVIDO / REVALIDADO] — `turbo_stream.replace` removia classes `flex flex-col flex-1 min-h-0` dos Turbo Frames de Drawer

- **Correção Aplicada (`7ff494e`):** `turbo_stream.replace` substituído por `turbo_stream.update` em `app/views/transactions/update.turbo_stream.erb`, `app/views/recurrences/create.turbo_stream.erb` e `app/views/recurrences/update.turbo_stream.erb`.
- **Revalidação Automatizada:** Os 3 specs de regressão em `spec/requests/ui_ux_modernization_spec.rb` (antes `pending`) executaram e passaram (`473 examples, 0 failures`).
- **Revalidação E2E (Browser Real):**
  - **Desktop `1440x900` (`PATCH /transactions/:id` + 2ª abertura):** `#transaction_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 884px`, `footerBottom: 883px`, `gapFooterToPanelBottom: 1px` *(antes: `353px`)*.
  - **Mobile `360x640` (`POST /recurrences` + 2ª abertura):** `#recurrence_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false` *(antes: `submitBottom: 792px`, cortado `152px` abaixo da viewport)*.
  - **Mobile `360x640` (`PATCH /recurrences/:id` + 2ª abertura):** `#recurrence_form_container` manteve `class="flex flex-col flex-1 min-h-0"` (`display: flex`), `panelBottom: 640px`, `submitBottom: 640px`, `submitVisibleInViewport: true`, `submitClippedByPanel: false`.

---

### BUG-02 [RESOLVIDO / REVALIDADO] — Violação `aria-hidden` com elemento descendente focado ao fechar o Drawer

- **Correção Aplicada (`7ff494e`):** `app/javascript/controllers/drawer_controller.js#close()` devolve o foco ao `returnFocusElement` (com `{ preventScroll: true }`) e aplica `blur()` se algum descendente ainda retiver foco **antes** de definir `aria-hidden="true"`.
- **Revalidação E2E (Browser Real):**
  - Fechamento via `Escape` e via submit em Desktop (`1440x900`) e Mobile (`360x640`): `ariaHidden: "true"`, `activeInsideDrawer: false`, foco restaurado no elemento gatilho (`Nova Transação` / FAB `Nova Recorrência`) e `0` avisos/erros no console (`diagnostics: []`).

---

## 5. Observações Não-Bloqueantes (Backlog Futuro / Baixa Prioridade)

- **OBS-01 (Baixo — Frontend):** `app/views/shared/_custom_select.html.erb` (campo `Frequência` do Drawer de Recorrências) e `app/javascript/controllers/custom_select_controller.js` ainda utilizam classes legadas (`bg-white dark:bg-slate-800 border-slate-300 text-sm rounded-lg`) em vez dos tokens semânticos (`bg-surface-card border-border-default rounded-xl`) e não aplicam Smart Flip.
- **OBS-02 (Baixo — Frontend):** `app/views/shared/ui/_flash_toast.html.erb`, `app/views/shared/ui/_empty_state.html.erb` e `app/views/transactions/new.html.erb` ainda contêm classes Tailwind legadas (`slate-*`, `emerald-*`, `rose-*`, `blue-*`) em vez de 100% tokens CSS.
