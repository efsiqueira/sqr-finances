# Relatório de Code Review: layout estável do Dashboard (`TS-004`, Artia 34311734)

- **Veredito:** **AJUSTES NECESSÁRIOS** (2 bloqueantes)
- **Data:** 2026-12-24
- **Commit auditado:** `c797ce5` contra `f4cc344`
- **Branch / Principal:** `fix/dashboard-stable-layout` -> `origin/master` (`f4cc344`) (sincronizada: sim; sem empilhamento: sim)
- **Spec de referência:** `docs/tech-specs/TS-004-layout-estavel-dashboard.md`
- **Arquivos de código de produção no diff:** **5** (`base.css`, `tokens.css`, `dashboard/index.html.erb`, `transactions/_list.html.erb`, `transactions/_row.html.erb`; exclui a spec e 1 arquivo de teste)
- **Gates prévios:** QA funcional (`docs/qa-report.md`, `c78039c`: **REPROVADO**) | Design QA: N/A (correção sem protótipo)

---

## 1. Critérios Auditados

| Critério | Status | Síntese |
| :--- | :--- | :--- |
| Escopo, Tamanho do PR e Higiene Git | Aprovado com ressalva | 5 arquivos de produção; `git diff --check` limpo. O extrato entrou no diff, mas o §7 do TS-004 o declara fora do escopo (SUG-01) |
| Segurança e Permissões/Isolamento | Aprovado | Só CSS e marcação; sem rotas, queries, entradas ou segredos novos. `brakeman` e `importmap audit` sem alertas |
| Arquitetura, Performance e UI Lifecycle | **Bloqueado** | BLOQ-01 e BLOQ-02. Sem JS novo |
| Contratos, Gates (QA + Design QA) e CI | **Bloqueado** | Sem mudança de API. CI local passa; QA reprovado pelo mesmo defeito do BLOQ-01 |

---

## 2. Achados Bloqueantes

### BLOQ-01 (`app/views/dashboard/index.html.erb:23`): subtítulo invade o seletor de período em 1440px ou mais
- **Causa:** a coluna do título é fixa em 18rem (`min-[90rem]:grid-cols-[18rem_...]`), mas `lg:flex-row` junta os dois textos `whitespace-nowrap` em uma linha.
- **Impacto:** viola CA-03 e CA-05. Com 3 recorrências em `pt-BR`, sobrepõe as abas em 8px (dia 28/09/2026) e 32px (personalizado); piora com mais recorrências. Mesmo defeito do `BUG-1` do QA.
- **Correção esperada:** duas linhas também a partir de 90rem (`min-[90rem]:flex-col` no `<p>` e `min-[90rem]:hidden` no `•`).
- **Situação:** essa correção já está no worktree, **sem commit**. Conferida numa cópia isolada: sobra 0px em 1440 e 1920px (`pt-BR` e `en`, dia/mês/ano/personalizado), sem mudança em 1024 e 1439px; `dashboard_spec.rb` local com 31 exemplos, 0 falhas. Falta commitar.

### BLOQ-02 (`app/views/transactions/_list.html.erb:24`): "selecionar todas" some entre 768px e cerca de 1279px de janela
- **Causa:** a linha que contém o único checkbox `selectAll` passou de `hidden md:block` para `hidden @min-[57rem]:block` (card com 912px ou mais).
- **Impacto:** regressão. Em tablets e notebooks pequenos (medido em 768, 1024 e 1248px) só resta marcar item por item; antes o controle aparecia a partir de 768px. Aparece normalmente em 1280px ou mais.
- **Correção esperada:** manter os cartões (eles eliminam o estouro em 768 e 1024px), mas oferecer um "selecionar todas" compacto a partir de `md` enquanto o card tiver menos de 57rem, com um teste que cubra a presença do controle.

---

## 3. Sugestões Não-Bloqueantes

- **SUG-01 (`docs/tech-specs/TS-004-layout-estavel-dashboard.md`, §6 e §7):** registrar o extrato por largura do card, o token `--scrim-gutter` e o popover centralizado, hoje fora do que a spec prevê.
- **SUG-02 (`app/assets/tailwind/tokens.css:53` e `:117`):** `--scrim-gutter` repete cor e opacidade de `--scrim-bg`. Derivar os dois de uma única definição evita que divirjam.
- **SUG-03 (`app/views/dashboard/index.html.erb`, menu "Personalizado"):** ele só centraliza a partir de `md`; entre 640 e 767px fica alinhado à esquerda do botão (dentro da tela). Ajustar se a intenção era centralizar desde `sm`.
- **SUG-04 (`app/assets/tailwind/base.css:103`):** a faixa da barra de rolagem escurece de imediato, enquanto o fundo do drawer leva 300ms. Diferença apenas cosmética.
- **SUG-05 (`spec/requests/dashboard_spec.rb`):** os testes conferem classes, não medidas, por isso o BLOQ-01 passou. A medição visual segue necessária no QA.

---

## 4. Evidências

| Verificação em `c797ce5` | Resultado |
| :--- | :--- |
| Build do Tailwind | OK |
| `rspec` | 670 exemplos, 0 falhas |
| `rubocop` | 135 arquivos, sem ofensas |
| `brakeman` / `importmap audit` | sem alertas |
| Menu, navegador, "Hoje" e botão entre períodos (360 a 1920px, `pt-BR` e `en`) | mesmas caixas |
| Abrir e fechar o drawer (390 a 1440px, claro e escuro) | 0px de deslocamento; cor da faixa igual à do fundo escurecido |
| Menus das linhas do extrato (primeira e última; 390, 1024 e 1440px) | visíveis, sem corte pelo `@container` |
| Menu "Personalizado" (390 a 1440px) | dentro da tela |

Medições em Chromium, numa cópia isolada com dados fictícios. Não cobri o modal de perfil (o QA cobriu), outros navegadores nem aparelhos físicos.

Fora do diff: o `ci.yml` dispara em push só para `main`, mas a principal é `master` (os PRs disparam normalmente).
