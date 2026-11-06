import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "menu"]

  connect() {
    this.closeHandler = this.closeOnOutsideClick.bind(this)
    this.keydownHandler = this.handleKeydown.bind(this)
    this.otherOpenedHandler = (event) => {
      if (event.detail?.target !== this) {
        this.close()
      }
    }

    document.addEventListener("click", this.closeHandler)
    document.addEventListener("keydown", this.keydownHandler)
    document.addEventListener("custom-select:opened", this.otherOpenedHandler)
  }

  disconnect() {
    document.removeEventListener("click", this.closeHandler)
    document.removeEventListener("keydown", this.keydownHandler)
    document.removeEventListener("custom-select:opened", this.otherOpenedHandler)
  }

  toggle(event) {
    event?.preventDefault()
    event?.stopPropagation()

    if (this.menuTarget.classList.contains("hidden")) {
      this.open()
    } else {
      this.close()
    }
  }

  open() {
    document.dispatchEvent(new CustomEvent("custom-select:opened", { detail: { target: this } }))

    // Fecha calendários abertos
    document.querySelectorAll(".flatpickr-calendar.open").forEach(cal => {
      cal._flatpickr?.close()
    })

    this.menuTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    this.menuTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }

  closeOnOutsideClick(event) {
    if (!this.element.contains(event.target)) {
      this.close()
    }
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      this.close()
    }
  }

  select() {
    this.close()
  }
}
