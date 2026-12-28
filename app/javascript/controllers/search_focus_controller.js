import { Controller } from "@hotwired/stimulus"
import { holdsComposition } from "keyboard/composition"
import { openLayer } from "keyboard/layers"

// Busca do Extrato (US-06). Fica no turbo-frame, que sobrevive à recarga da
// lista: o campo é recriado a cada resposta e o foco precisa passar para o novo.
export default class extends Controller {
  static targets = ["input", "field"]

  connect() {
    this.composing = false
    this.unanswered = false
    this.forgetTypingOnLink = this.forgetTypingOnLink.bind(this)
    this.element.addEventListener("click", this.forgetTypingOnLink)
    this.keepFocusOnRender = this.keepFocusOnRender.bind(this)
    this.element.addEventListener("turbo:before-frame-render", this.keepFocusOnRender)
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-frame-render", this.keepFocusOnRender)
    this.element.removeEventListener("click", this.forgetTypingOnLink)
    cancelAnimationFrame(this.resubmitFrame)
  }

  // Lê o valor e o cursor no instante da troca: dá para digitar enquanto a resposta chega
  keepFocusOnRender(event) {
    const render = event.detail.render
    event.detail.render = (currentFrame, newFrame) => {
      const live = this.liveState()
      render(currentFrame, newFrame)
      if (live) this.restore(live)
    }

    // Trocar o campo no meio de um acento o corromperia: a troca espera a composição
    if (!this.composing || !holdsComposition(this.pendingText)) return

    event.preventDefault()
    const { resume } = event.detail
    this.element.addEventListener("compositionend", () => setTimeout(resume), { once: true })
  }

  typed(event) {
    this.composing = event.isComposing
    this.pendingText = event.data
    this.unanswered = true
    this.hideTip()
  }

  startComposition() {
    this.composing = true
  }

  endComposition() {
    this.composing = false
  }

  // Link da lista (limpar filtros, paginação): vale o que o servidor responder
  forgetTypingOnLink(event) {
    if (event.target.closest("a")) this.unanswered = false
  }

  // Esc só tira o foco: texto, filtro e seleção ficam
  leave(event) {
    if (event.isComposing || openLayer() !== "search") return

    event.preventDefault()
    this.inputTarget.blur()
  }

  // Dica: no foco que chega por Tab (no mouse é só CSS)
  showTip() {
    this.fieldTarget.dataset.keyTip = "visible"
  }

  hideTip() {
    delete this.fieldTarget.dataset.keyTip
  }

  // Com foco, ou com texto ainda sem resposta depois de Esc, Tab ou clique fora
  liveState() {
    if (!this.hasInputTarget) return null

    const input = this.inputTarget
    const focused = document.activeElement === input
    if (!focused && !this.unanswered) return null

    const { value, selectionStart, selectionEnd, selectionDirection } = input
    return { focused, value, selectionStart, selectionEnd, selectionDirection }
  }

  restore({ focused, value, selectionStart, selectionEnd, selectionDirection }) {
    if (!this.hasInputTarget) return

    const input = this.inputTarget
    const answered = input.value
    input.value = value
    if (focused) {
      input.focus({ preventScroll: true })
      input.setSelectionRange(selectionStart, selectionEnd, selectionDirection)
    }

    // O envio agendado pelo formulário antigo se perde com ele: refaz no novo,
    // já conectado no próximo quadro
    this.unanswered = value.trim() !== answered.trim()
    if (!this.unanswered) return

    this.resubmitFrame = requestAnimationFrame(() => {
      input.dispatchEvent(new Event("input", { bubbles: true }))
    })
  }
}
