// Uma linha trocada por Turbo Stream leva o foco junto para o topo da página.
// Devolve o foco ao controle que está na mesma posição da linha nova (US-04).
const FOCUSABLE = 'a[href], button:not([disabled]), input:not([type="hidden"]):not([disabled]), select:not([disabled])'

function focusables(element) {
  return Array.from(element.querySelectorAll(FOCUSABLE)).filter((item) => item.getClientRects().length > 0)
}

document.addEventListener("turbo:before-stream-render", (event) => {
  const render = event.detail.render

  event.detail.render = async (stream) => {
    // Lido na hora da troca: dá para andar com Tab enquanto a resposta chega
    const target = stream.action === "replace" ? document.getElementById(stream.target) : null
    const index = target?.contains(document.activeElement) ? focusables(target).indexOf(document.activeElement) : -1

    await render(stream)

    if (index < 0 || document.activeElement !== document.body) return
    const replacement = document.getElementById(stream.target)
    if (replacement) focusables(replacement)[index]?.focus({ preventScroll: true })
  }
})
