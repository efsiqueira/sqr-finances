import { Controller } from "@hotwired/stimulus"
import { openLayer } from "keyboard/layers"

export default class extends Controller {
  static targets = ["dialog"]

  connect() {
    document.body.classList.add("overflow-hidden")
  }

  disconnect() {
    document.body.classList.remove("overflow-hidden")
  }

  close(event) {
    if (event) event.preventDefault()
    const frame = this.element.closest("turbo-frame")
    if (frame) {
      frame.innerHTML = ""
      frame.removeAttribute("src")
    } else {
      this.element.remove()
    }
  }

  closeWithKeyboard(event) {
    if (event.key === "Escape") {
      if (event.repeat || event.defaultPrevented || ["dialog", "calendar", "menu"].includes(openLayer())) return

      this.close(event)
    }
  }

  closeBackground(event) {
    if (event.target === event.currentTarget) {
      this.close(event)
    }
  }
}
