import { Controller } from "@hotwired/stimulus"
import { holdsComposition } from "keyboard/composition"

export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  debounceSubmit(event) {
    clearTimeout(this.timeout)
    // Acento pendente: o compositionend envia o texto pronto
    if (event?.isComposing && holdsComposition(event.data)) return

    this.timeout = setTimeout(() => {
      this.element.requestSubmit()
    }, 350)
  }
}
