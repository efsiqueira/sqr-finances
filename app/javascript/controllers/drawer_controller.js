import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["backdrop", "panel"]
  static values = {
    id: String
  }

  connect() {
    this.isOpen = false
    this.closeTimer = null
    this.returnFocusElement = null

    this.handleOpenEvent = this.handleOpenEvent.bind(this)
    this.handleKeydown = this.handleKeydown.bind(this)
    this.handleFrameLoad = this.handleFrameLoad.bind(this)

    document.addEventListener("drawer:open", this.handleOpenEvent)
    document.addEventListener("keydown", this.handleKeydown)
    this.element.addEventListener("turbo:frame-load", this.handleFrameLoad)
  }

  disconnect() {
    document.removeEventListener("drawer:open", this.handleOpenEvent)
    document.removeEventListener("keydown", this.handleKeydown)
    this.element.removeEventListener("turbo:frame-load", this.handleFrameLoad)

    if (this.closeTimer) {
      clearTimeout(this.closeTimer)
      this.closeTimer = null
    }

    if (this.isOpen) {
      document.body.classList.remove("overflow-hidden")
    }
  }

  handleOpenEvent(event) {
    const targetId = event.detail?.id
    const myId = this.hasIdValue ? this.idValue : this.element.id
    if (targetId && targetId !== myId) return

    this.returnFocusElement = event.detail?.triggerElement || document.activeElement
    this.open()
  }

  open() {
    if (this.closeTimer) {
      clearTimeout(this.closeTimer)
      this.closeTimer = null
    }

    this.isOpen = true
    this.element.classList.remove("hidden")
    this.element.setAttribute("aria-hidden", "false")
    document.body.classList.add("overflow-hidden")

    requestAnimationFrame(() => {
      if (this.hasBackdropTarget) {
        this.backdropTarget.classList.remove("opacity-0")
        this.backdropTarget.classList.add("opacity-100")
      }
      if (this.hasPanelTarget) {
        this.panelTarget.classList.remove("translate-y-full", "sm:translate-x-full", "sm:translate-y-0")
        this.panelTarget.classList.add("translate-y-0", "sm:translate-x-0")
      }
    })
  }

  close() {
    if (!this.isOpen) return
    this.isOpen = false

    const focusTarget = this.returnFocusElement
    this.returnFocusElement = null

    if (focusTarget && focusTarget.isConnected && typeof focusTarget.focus === "function") {
      focusTarget.focus({ preventScroll: true })
    }

    if (this.element.contains(document.activeElement) && typeof document.activeElement.blur === "function") {
      document.activeElement.blur()
    }

    this.element.setAttribute("aria-hidden", "true")

    if (this.hasBackdropTarget) {
      this.backdropTarget.classList.remove("opacity-100")
      this.backdropTarget.classList.add("opacity-0")
    }
    if (this.hasPanelTarget) {
      this.panelTarget.classList.remove("translate-y-0", "sm:translate-x-0")
      this.panelTarget.classList.add("translate-y-full", "sm:translate-x-full")
    }

    this.closeTimer = setTimeout(() => {
      this.element.classList.add("hidden")
      document.body.classList.remove("overflow-hidden")
      this.closeTimer = null
    }, 280)
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.close()
    }
  }

  handleKeydown(event) {
    if (!this.isOpen) return
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    }
  }

  handleFrameLoad() {
    if (!this.isOpen) return
    const firstInput = this.element.querySelector("input:not([type='hidden']):not([disabled]):not([type='radio'])")
    if (firstInput && typeof firstInput.focus === "function") {
      firstInput.focus({ preventScroll: true })
    }
  }
}
