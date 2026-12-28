import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "menu"]

  connect() {
    this.handleOutsideClick = this.handleOutsideClick.bind(this)
    this.handleKeydown = this.handleKeydown.bind(this)
    this.handleOtherOpen = this.handleOtherOpen.bind(this)

    document.addEventListener("click", this.handleOutsideClick)
    document.addEventListener("keydown", this.handleKeydown)
    document.addEventListener("dropdown:open", this.handleOtherOpen)
  }

  disconnect() {
    document.removeEventListener("click", this.handleOutsideClick)
    document.removeEventListener("keydown", this.handleKeydown)
    document.removeEventListener("dropdown:open", this.handleOtherOpen)
  }

  toggle(event) {
    event.stopPropagation()
    if (this.isOpen()) {
      this.close()
    } else {
      this.open()
    }
  }

  open() {
    document.dispatchEvent(new CustomEvent("dropdown:open", { detail: { element: this.element } }))
    if (this.hasMenuTarget) {
      this.menuTarget.classList.remove("hidden")
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "true")
    }
  }

  close() {
    document.querySelectorAll(".flatpickr-calendar.open").forEach((cal) => {
      cal._flatpickr?.close()
    })
    if (this.hasMenuTarget) {
      this.menuTarget.classList.add("hidden")
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "false")
    }
  }

  isOpen() {
    return this.hasMenuTarget && !this.menuTarget.classList.contains("hidden")
  }

  handleOutsideClick(event) {
    if (!this.isOpen()) return
    if (event.target.closest(".flatpickr-calendar")) return
    if (!this.element.contains(event.target)) {
      this.close()
    }
  }

  handleKeydown(event) {
    if (!this.isOpen()) return
    if (event.key === "Escape" && !event.repeat && !event.defaultPrevented) {
      if (document.querySelector(".flatpickr-calendar.open")) return
      event.preventDefault()
      this.close()
      if (this.hasButtonTarget) {
        this.buttonTarget.focus()
      }
    }
  }

  handleOtherOpen(event) {
    if (event.detail?.element !== this.element && this.isOpen()) {
      this.close()
    }
  }
}
