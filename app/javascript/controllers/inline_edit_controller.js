import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input", "text"]

  connect() {
    this.originalValue = this.inputTarget.value
    this.submitting = false
    this.cancelled = false
  }

  start(event) {
    event?.preventDefault()
    event?.stopPropagation()
    this.cancelled = false
    this.submitting = false

    // Garante que o texto original suma completamente (evita conflito entre .inline-flex e .hidden)
    this.displayTarget.style.display = "none"
    this.displayTarget.classList.add("hidden")

    // Exibe o formulário inline no exato lugar do texto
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
    }
  }

  saveOnBlur() {
    if (this.submitting || this.cancelled) return
    this.save()
  }

  submit(event) {
    event?.preventDefault()
    this.save()
  }

  save() {
    if (this.cancelled) return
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
    this.formTarget.requestSubmit()
  }
}
