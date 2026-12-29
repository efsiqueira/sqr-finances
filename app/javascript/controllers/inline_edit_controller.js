import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input", "text"]

  connect() {
    this.originalValue = this.inputTarget.value
    this.submitting = false
    this.cancelled = false
  }

  start(event) {
    // Em linha selecionável, Shift + Clique seleciona intervalo (bulk-selection)
    if (event?.shiftKey && this.element.closest('[role="row"]')?.querySelector('input[type="checkbox"]')) return

    event?.preventDefault()
    event?.stopPropagation()
    this.cancelled = false
    this.submitting = false

    // Oculta o texto original com precisão sem causar layout shift
    this.displayTarget.style.display = "none"
    this.displayTarget.classList.add("hidden")

    // Exibe o input inline
    this.formTarget.style.display = "inline-flex"
    this.formTarget.classList.remove("hidden")

    this.inputTarget.focus()
    this.inputTarget.select()
  }

  cancel() {
    this.cancelled = true
    this.submitting = false
    this.inputTarget.value = this.originalValue
    if (this.hasTextTarget) this.textTarget.textContent = this.originalValue
    this.closeForm()
    this.element.classList.remove("opacity-60")
  }

  closeForm() {
    this.formTarget.style.display = "none"
    this.formTarget.classList.add("hidden")

    this.displayTarget.style.display = ""
    this.displayTarget.classList.remove("hidden")
  }

  // Enter e Esc devolvem o foco ao título; Tab salva no blur e segue adiante
  handleKeydown(event) {
    if (event.isComposing || (event.key !== "Escape" && event.key !== "Enter")) return

    event.preventDefault()
    if (event.repeat) return

    if (event.key === "Escape") {
      this.cancel()
      this.focusTitle()
    } else {
      this.save({ focusTitle: true })
    }
  }

  saveOnBlur() {
    if (this.submitting || this.cancelled) return
    this.save()
  }

  save({ focusTitle = false } = {}) {
    if (this.submitting || this.cancelled) return

    const trimmed = this.inputTarget.value.trim()
    const unchanged = !trimmed || trimmed === this.originalValue
    if (unchanged) {
      this.cancel()
    } else {
      this.submitting = true
      this.element.classList.add("opacity-60")
      if (this.hasTextTarget) this.textTarget.textContent = trimmed
      this.closeForm()
    }

    // Antes de enviar: a troca da linha devolve o foco à mesma posição (preserve_focus)
    if (focusTitle) this.focusTitle()
    if (!unchanged) this.formTarget.requestSubmit()
  }

  focusTitle() {
    this.displayTarget.focus({ preventScroll: true })
  }

  // Erro fora do Turbo Stream (ex.: 500) trocaria a página inteira: fica aqui
  handleResponse(event) {
    const { fetchResponse } = event.detail
    if (!fetchResponse.succeeded && !this.isStream(fetchResponse)) event.preventDefault()
  }

  handleSubmitEnd(event) {
    this.submitting = false
    this.element.classList.remove("opacity-60")
    if (event.detail?.success) return

    // O aviso do 422 vem do servidor; sem resposta utilizável, sai daqui
    if (!this.isStream(event.detail?.fetchResponse)) this.showError()
    if (!this.element.isConnected) return

    this.cancel()
    const row = this.element.closest('[role="row"], turbo-frame')
    if (document.activeElement === document.body || row?.contains(document.activeElement)) this.focusTitle()
  }

  isStream(fetchResponse) {
    return Boolean(fetchResponse?.contentType?.includes("turbo-stream"))
  }

  showError() {
    const toast = document.getElementById("title_error_toast")
    if (toast) document.getElementById("flash_messages")?.prepend(toast.content.cloneNode(true))
  }
}
