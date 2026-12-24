# Design QA: PR-2 em `014cf67` (reteste)

- **Veredito:** APROVADO (V-01 e V-02 corrigidos)
- **Data:** 23/12/2026 · porta 3031, banco próprio
- **V-01:** histórico com ano e separador, em pt-BR e en.
- **V-02:** spinner e botões com aparência de desabilitados; painel não fecha durante o envio. Visto em 1440 claro e 390 escuro. Alerta 422 visto em 390 claro.
- **Ressalva nova, não bloqueia:** em 390, "Aplicando troca..." quebra em 2 linhas.
- As diferenças não bloqueantes abaixo não foram reverificadas (o commit não altera esses layouts). Tablet não foi reaberto neste reteste.

---

# Design QA: PR-2 (tela de planos self-service)

- **Veredito:** REPROVADO (2 diferenças bloqueantes, ambas de correção pequena)
- **Commit:** `5b9637a` · **Data:** 23/12/2026
- **Referência:** `/home/efsiqueira/OpenBot/Shared/planos-prototipo/` e `docs/tech-specs/TS-003` §4. Método por imagens autorizado pelo usuário no lugar do Penpot.
- **Ambiente:** app e banco isolados (porta 3031), navegador do OpenBot, dados de exemplo. Comparação visual a olho, sem diff de pixels.

## Bloqueantes

### V-01: histórico mostra a data sem o ano
- **Reproduzir:** abrir `/plans` com trocas no histórico.
- **Esperado (protótipos 01, 09, 13, 14):** `20/12/2026 · 11:05`.
- **Atual:** `20/12 11:05`. Em histórico permanente, trocas de anos diferentes ficam iguais.
- **Suspeito:** `app/views/plans/_history.html.erb:63` (`l(log.created_at, format: :short)`).

### V-02: estado "Enviando" não trava o painel
- **Reproduzir:** abrir a revisão, segurar a resposta do envio, clicar em "Confirmar troca" e depois em "Cancelar".
- **Esperado (protótipo 04, TS-003 §4.2):** botões travados e "Aplicando troca..." com spinner.
- **Atual:** só o botão de confirmar fica desabilitado, sem spinner e sem aparência de desabilitado. "Cancelar" e "×" seguem ativos; "Cancelar" fecha o painel com o envio em andamento, e o usuário pode achar que cancelou a troca.
- **Suspeitos:** `app/views/plans/_review_drawer.html.erb:182`, `app/javascript/controllers/drawer_controller.js`.

## Não bloqueantes
- 390px: faixa de metadados em 2 colunas; TS-003 e protótipo 09 pedem 3 (`_current_plan_card.html.erb`, `grid-cols-2`).
- 1024px: metadados ao lado do cabeçalho; protótipo 14 pede faixa abaixo. CTA "Fazer upgrade para Enterprise" quebra em 2 linhas.
- 768px: nos cards, preço fica abaixo da descrição (protótipo 13: à direita, junto do botão).
- Painel: destino gratuito mostra "Gratuito" no lugar de "Sem custo"; fundo desfocado.
- Fora do diff (componentes já existentes): sidebar de 240px em 768/1024 (protótipo usa trilho de ícones), selo "PRO" no lugar de "Plano Pro", modal de perfil, menu de idioma e toast.

## Cobertura

| Imagem | Viewport | Temas verificados | Resultado |
| --- | --- | --- | --- |
| 01 tela | 1440 | claro, escuro | V-01 |
| 02 upgrade | 1440 | claro | ok |
| 03 downgrade | 1440 | claro, escuro | ok |
| 04 estados | 1440 | claro | V-02; personalizado, erro 422, fora da grade, histórico vazio e toasts ok |
| 05 editar perfil | 1440 | claro | bloco "Plano atual" ok |
| 09 mobile | 390 | claro, escuro (topo) | V-01; ressalva dos metadados |
| 10 menu mobile | 390 | escuro | ok |
| 11 revisão mobile | 390 | escuro (upgrade) | ok |
| 13 tablet | 768 | claro | ressalvas acima |
| 14 tablet | 1024 | escuro | ressalvas acima |
| 15 revisão tablet | 768 | claro (downgrade) | ok |

Não verificado: a combinação de tema que não aparece na tabela para cada imagem.

---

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
