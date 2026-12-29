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

    document.querySelectorAll(".flatpickr-calendar.open").forEach((cal) => {
      cal._flatpickr?.close()
    })

    this.menuTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")

    // Smart Flip anti-clipping near viewport bottom
    const rect = this.buttonTarget.getBoundingClientRect()
    const menuHeight = this.menuTarget.offsetHeight || 160
    const spaceBelow = window.innerHeight - rect.bottom
    const openUpward = spaceBelow < menuHeight + 16 && rect.top > menuHeight + 16

    this.menuTarget.classList.toggle("bottom-full", openUpward)
    this.menuTarget.classList.toggle("mb-1", openUpward)
    this.menuTarget.classList.toggle("top-full", !openUpward)
    this.menuTarget.classList.toggle("mt-1", !openUpward)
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
    if (event.key !== "Escape" || event.defaultPrevented || this.menuTarget.classList.contains("hidden")) return

    event.preventDefault()
    this.close()
    this.buttonTarget.focus({ preventScroll: true })
  }

  select() {
    this.close()
  }
}
