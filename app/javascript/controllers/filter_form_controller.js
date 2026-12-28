import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  debounceSubmit(event) {
    clearTimeout(this.timeout)
    // Acento ou IME pendente: o compositionend envia o texto pronto
    if (event?.isComposing) return

    this.timeout = setTimeout(() => {
      this.element.requestSubmit()
    }, 350)
  }
}
