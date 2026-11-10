import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["backdrop", "panel"]

  connect() {
    this.isOpen = false
    this.closeTimeout = null
    this.boundKeydown = this.handleKeydown.bind(this)
    window.addEventListener("keydown", this.boundKeydown)

    this.boundOpen = this.open.bind(this)
    window.addEventListener("drawer:open", this.boundOpen)

    this.boundClose = this.close.bind(this)
    window.addEventListener("drawer:close", this.boundClose)
  }

  disconnect() {
    if (this.closeTimeout) clearTimeout(this.closeTimeout)
    window.removeEventListener("keydown", this.boundKeydown)
    window.removeEventListener("drawer:open", this.boundOpen)
    window.removeEventListener("drawer:close", this.boundClose)
    document.body.classList.remove("overflow-hidden")
  }

  open(event) {
    if (event) event.preventDefault()
    if (this.closeTimeout) {
      clearTimeout(this.closeTimeout)
      this.closeTimeout = null
    }
    this.isOpen = true
    this.element.classList.remove("hidden")

    // Forçar reflow para acionar transições CSS suaves
    void this.element.offsetHeight

    if (this.hasBackdropTarget) {
      this.backdropTarget.classList.remove("opacity-0")
      this.backdropTarget.classList.add("opacity-100")
    }

    if (this.hasPanelTarget) {
      this.panelTarget.classList.remove("translate-x-full")
      this.panelTarget.classList.add("translate-x-0")
    }

    document.body.classList.add("overflow-hidden")

    // Focar no primeiro input de texto do formulário se disponível
    requestAnimationFrame(() => {
      const firstInput = this.element.querySelector("input:not([type=hidden]):not([disabled]), select:not([disabled])")
      if (firstInput) firstInput.focus()
    })
  }

  close(event) {
    if (event) event.preventDefault()
    if (!this.isOpen && this.element.classList.contains("hidden")) return

    this.isOpen = false

    if (this.hasBackdropTarget) {
      this.backdropTarget.classList.remove("opacity-100")
      this.backdropTarget.classList.add("opacity-0")
    }

    if (this.hasPanelTarget) {
      this.panelTarget.classList.remove("translate-x-0")
      this.panelTarget.classList.add("translate-x-full")
    }

    document.body.classList.remove("overflow-hidden")

    if (this.closeTimeout) clearTimeout(this.closeTimeout)
    this.closeTimeout = setTimeout(() => {
      if (!this.isOpen) {
        this.element.classList.add("hidden")
      }
      this.closeTimeout = null
    }, 300)
  }

  closeOnBackdrop(event) {
    if (event.target === event.currentTarget) {
      this.close(event)
    }
  }

  handleKeydown(event) {
    if (event.key === "Escape" && this.isOpen) {
      this.close(event)
    }
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.close()
    }
  }
}
