import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input", "text"]

  connect() {
    this.originalValue = this.inputTarget.value
    this.submitting = false
  }

  start(event) {
    event?.preventDefault()
    event?.stopPropagation()
    this.displayTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    this.inputTarget.focus()
    this.inputTarget.select()
  }

  cancel() {
    this.inputTarget.value = this.originalValue
    this.formTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
    this.submitting = false
    this.element.classList.remove("opacity-60")
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.cancel()
    }
  }

  saveOnBlur() {
    if (this.submitting) return
    this.save()
  }

  submit(event) {
    event?.preventDefault()
    this.save()
  }

  save() {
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
