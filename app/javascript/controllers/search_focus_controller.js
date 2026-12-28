import { Controller } from "@hotwired/stimulus"
import { openLayer } from "keyboard/layers"

// Busca do Extrato (US-06). Fica no turbo-frame, que sobrevive à recarga da
// lista: o campo é recriado a cada resposta e o foco precisa passar para o novo.
export default class extends Controller {
  static targets = ["input", "field"]

  connect() {
    this.keepFocusOnRender = this.keepFocusOnRender.bind(this)
    this.element.addEventListener("turbo:before-frame-render", this.keepFocusOnRender)
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-frame-render", this.keepFocusOnRender)
    cancelAnimationFrame(this.resubmitFrame)
  }

  // Lê o valor e o cursor no instante da troca: dá para digitar enquanto a resposta chega
  keepFocusOnRender(event) {
    const render = event.detail.render
    event.detail.render = (currentFrame, newFrame) => {
      const live = this.focusedState()
      render(currentFrame, newFrame)
      if (live) this.restore(live)
    }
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

  focusedState() {
    if (!this.hasInputTarget || document.activeElement !== this.inputTarget) return null

    const { value, selectionStart, selectionEnd, selectionDirection } = this.inputTarget
    return { value, selectionStart, selectionEnd, selectionDirection }
  }

  restore({ value, selectionStart, selectionEnd, selectionDirection }) {
    if (!this.hasInputTarget) return

    const input = this.inputTarget
    const answered = input.value
    input.value = value
    input.focus({ preventScroll: true })
    input.setSelectionRange(selectionStart, selectionEnd, selectionDirection)

    // O envio agendado pelo formulário antigo se perde com ele: refaz no novo,
    // já conectado no próximo quadro
    if (value.trim() === answered.trim()) return

    this.resubmitFrame = requestAnimationFrame(() => {
      input.dispatchEvent(new Event("input", { bubbles: true }))
    })
  }
}
