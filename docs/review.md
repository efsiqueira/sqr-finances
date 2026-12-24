# Relatório de Code Review: layout estável do Dashboard (`TS-004`, Artia 34311734)

- **Veredito:** **APROVADO** (código; 0 bloqueantes). Push e PR só depois do reteste de QA em `eb1c6e3`
- **Data:** 2026-12-24
- **Commit auditado:** `eb1c6e3` (correções `707d566` e `eb1c6e3` sobre `c797ce5`)
- **Branch / Principal:** `fix/dashboard-stable-layout` -> `origin/master` (`f4cc344`) (sincronizada: sim; sem empilhamento: sim)
- **Spec de referência:** `docs/tech-specs/TS-004-layout-estavel-dashboard.md`
- **Arquivos de código de produção no diff:** **6** (os 5 anteriores e `bulk_selection_controller.js`)
- **Gates prévios:** QA funcional (`docs/qa-report.md`: **REPROVADO em `c797ce5`**, reteste pendente) | Design QA: N/A (correção sem protótipo)

---

## 1. Critérios Auditados

| Critério | Status | Síntese |
| :--- | :--- | :--- |
| Escopo, Tamanho do PR e Higiene Git | Aprovado com ressalva | 6 arquivos de produção; `git diff --check` limpo. O extrato segue listado como fora do escopo no §7 (SUG-01) |
| Segurança e Permissões/Isolamento | Aprovado | Sem rotas, queries ou entradas novas. `brakeman` e `importmap audit` sem alertas |
| Arquitetura, Performance e UI Lifecycle | Aprovado | BLOQ-01 e BLOQ-02 resolvidos; o controller sincroniza os dois "selecionar todas" sem listeners novos |
| Contratos, Gates (QA + Design QA) e CI | Aprovado com pendência | Sem mudança de API; CI local passa; falta o reteste de QA |

---

## 2. Achados Bloqueantes

Nenhum em aberto.

| Achado | Correção | Conferência |
| :--- | :--- | :--- |
| BLOQ-01: subtítulo invadia o seletor de período em 1440px ou mais | `707d566` | Sobra 0px em 1440 e 1920px (`pt-BR` e `en`; dia, mês, ano e personalizado); 1024 e 1439px sem estouro |
| BLOQ-02: "selecionar todas" sumia entre 768 e cerca de 1279px | `eb1c6e3` | Um único controle visível em 768, 1024, 1248, 1279, 1280, 1440 e 1920px; nenhum abaixo de `md`, como antes |

No BLOQ-02 também conferi: marcar tudo (25 itens), seleção parcial (estado indeterminado), desmarcar, limpar pela barra de ações e manter a seleção ao passar de cartões para tabela. O checkbox compacto está alinhado com os das linhas.

---

## 3. Sugestões Não-Bloqueantes (mantidas)

- **SUG-01 (`docs/tech-specs/TS-004-layout-estavel-dashboard.md`, §6 e §7):** registrar o extrato por largura do card, o token `--scrim-gutter` e o popover centralizado.
- **SUG-02 (`app/assets/tailwind/tokens.css:53` e `:117`):** derivar `--scrim-gutter` e `--scrim-bg` de uma única definição.
- **SUG-03 (`app/views/dashboard/index.html.erb`, menu "Personalizado"):** centraliza só a partir de `md`; entre 640 e 767px fica alinhado à esquerda.
- **SUG-04 (`app/assets/tailwind/base.css:103`):** a faixa da barra de rolagem escurece de imediato, o fundo do drawer leva 300ms.
- **SUG-05 (`spec/requests/dashboard_spec.rb`):** os testes novos conferem classes, não medidas nem o clique; a conferência visual segue no QA.

---

## 4. Evidências

| Verificação em `eb1c6e3` | Resultado |
| :--- | :--- |
| Build do Tailwind | OK |
| `rspec` | 672 exemplos, 0 falhas |
| `rubocop` | 135 arquivos, sem ofensas |
| `brakeman` / `importmap audit` | sem alertas |
| Rolagem horizontal nas larguras medidas | 0px |

Medições em Chromium, numa cópia isolada com dados fictícios. Não repeti drawer e popovers (não mudaram desde `c797ce5`) nem cobri outros navegadores ou aparelhos físicos.
