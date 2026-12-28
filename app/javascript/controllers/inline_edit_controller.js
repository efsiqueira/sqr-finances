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

    this.formTarget.style.display = "none"
    this.formTarget.classList.add("hidden")

    this.displayTarget.style.display = ""
    this.displayTarget.classList.remove("hidden")
    this.element.classList.remove("opacity-60")
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.cancel()
    } else if (event.key === "Enter") {
      event.preventDefault()
      this.save()
    }
  }

  saveOnBlur() {
    if (this.submitting || this.cancelled) return
    this.save()
  }

  save() {
    if (this.submitting || this.cancelled) return

    const trimmed = this.inputTarget.value.trim()
    if (!trimmed || trimmed === this.originalValue) {
      this.cancel()
      return
    }

    this.submitting = true
    this.element.classList.add("opacity-60")
    if (this.hasTextTarget) {
      this.textTarget.textContent = trimmed
    }

    // Dispara a submissão via Turbo
    this.formTarget.requestSubmit()
  }

  handleSubmitEnd(event) {
    this.submitting = false
    this.element.classList.remove("opacity-60")
    if (!event.detail?.success) {
      this.cancel()
    }
  }
}
