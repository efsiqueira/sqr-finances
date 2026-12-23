# Design QA: PR-3 (admin: plano, prévia de impacto e histórico)

- **Veredito:** APROVADO (nenhuma diferença bloqueante)
- **Commit:** `b4b37ab` · **Data:** 23/12/2026
- **Referência:** `/home/efsiqueira/OpenBot/Shared/planos-prototipo/` e `docs/tech-specs/TS-003` §4.4. Método por imagens autorizado pelo usuário no lugar do Penpot.
- **Ambiente:** app e banco isolados (porta 3032), navegador do OpenBot, dados de exemplo. Comparação visual a olho, sem diff de pixels.

## Cobertura

| Imagem | Viewport | Temas verificados | Resultado |
| --- | --- | --- | --- |
| 06 lista | 1440 | claro | ok (filtro de plano e selo "Personalizado") |
| 07 detalhe | 1440 | claro, escuro | ok (radio cards, prévia, motivo, rodapé, histórico) |
| 08 erro sem motivo | 1440 | claro | ok (alerta, campo em vermelho, escolhas mantidas) |
| 12 mobile | 390 | escuro (claro visto antes da correção do selo) | ok, sem rolagem horizontal da página |
| 16 tablet | 768 | claro | ok (cards em 1 coluna, botões empilhados) |

Não verificado: a combinação de tema que não aparece na tabela para cada imagem.

## Não bloqueantes (já existiam antes do PR)
- Cabeçalho "Painel Administrativo" e subtítulo diferentes de "Administração"; abas com rolagem em 390/768.
- Cards de receitas, despesas e saldo, e listas de movimentações e recorrências, ausentes no protótipo.
- Textos "Promover a Administrador" e "Usuário Comum"; ação "Tornar Admin" na lista.
- Sidebar de 240px em 768 (protótipo usa trilho de ícones). O item "Planos" não aparece porque vem do PR-2.
