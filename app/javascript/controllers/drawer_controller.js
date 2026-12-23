import { Controller } from "@hotwired/stimulus"

const FOCUSABLE_SELECTOR = [
  'a[href]',
  'area[href]',
  'button:not([disabled])',
  'input:not([type="hidden"]):not([disabled])',
  'select:not([disabled])',
  'textarea:not([disabled])',
  '[tabindex]:not([tabindex="-1"])'
].join(', ')

export default class extends Controller {
  static targets = ["backdrop", "panel"]
  static values = {
    id: String
  }

  connect() {
    this.isOpen = false
    this.closeTimer = null
    this.returnFocusElement = null
    this.restoreFallbackOnClose = false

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
    this.restoreFallbackOnClose = false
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
      this.focusInitialElement()
    })
  }

  close() {
    if (!this.isOpen) return
    this.isOpen = false

    const focusTarget = this.returnFocusElement
    const useFallback = this.restoreFallbackOnClose
    this.returnFocusElement = null
    this.restoreFallbackOnClose = false

    this.restoreFocus(focusTarget, useFallback)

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
      if (useFallback && (!document.activeElement || document.activeElement === document.body)) {
        this.focusFallbackElement()
      }
      this.closeTimer = null
    }, 280)
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.restoreFallbackOnClose = true
      this.close()
    }
  }

  handleKeydown(event) {
    if (!this.isOpen) return

    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
      return
    }

    if (event.key === "Tab") {
      this.trapFocus(event)
    }
  }

  handleFrameLoad() {
    if (!this.isOpen) return
    this.focusInitialElement()
  }

  focusableElements() {
    const container = this.hasPanelTarget ? this.panelTarget : this.element
    return Array.from(container.querySelectorAll(FOCUSABLE_SELECTOR)).filter((el) => {
      if (el.disabled) return false
      if (el.getAttribute("aria-hidden") === "true") return false
      if (el.offsetParent === null && getComputedStyle(el).position !== "fixed") return false
      return true
    })
  }

  focusInitialElement() {
    if (!this.isOpen) return
    if (this.element.contains(document.activeElement)) return

    const firstInput = this.element.querySelector("input:not([type='hidden']):not([disabled]):not([type='radio']), textarea:not([disabled])")
    if (firstInput && firstInput.offsetParent !== null && typeof firstInput.focus === "function") {
      firstInput.focus({ preventScroll: true })
      return
    }

    const focusables = this.focusableElements()
    if (focusables.length > 0) {
      focusables[0].focus({ preventScroll: true })
      return
    }

    if (this.hasPanelTarget) {
      if (!this.panelTarget.hasAttribute("tabindex")) {
        this.panelTarget.setAttribute("tabindex", "-1")
      }
      this.panelTarget.focus({ preventScroll: true })
    }
  }

  trapFocus(event) {
    const focusables = this.focusableElements()
    if (focusables.length === 0) {
      event.preventDefault()
      this.focusInitialElement()
      return
    }

    const first = focusables[0]
    const last = focusables[focusables.length - 1]
    const active = document.activeElement

    if (!this.element.contains(active)) {
      event.preventDefault()
      ;(event.shiftKey ? last : first).focus({ preventScroll: true })
      return
    }

    if (event.shiftKey && active === first) {
      event.preventDefault()
      last.focus({ preventScroll: true })
    } else if (!event.shiftKey && active === last) {
      event.preventDefault()
      first.focus({ preventScroll: true })
    }
  }

  restoreFocus(focusTarget, useFallback) {
    if (focusTarget && focusTarget.isConnected && typeof focusTarget.focus === "function") {
      focusTarget.focus({ preventScroll: true })
      return
    }

    if (useFallback) {
      this.focusFallbackElement()
    }
  }

  focusFallbackElement() {
    const fallback = document.querySelector("[data-drawer-focus-fallback], #current_plan_card, main h1")
    if (!fallback || typeof fallback.focus !== "function") return

    if (!fallback.hasAttribute("tabindex")) {
      fallback.setAttribute("tabindex", "-1")
    }
    fallback.focus({ preventScroll: true })
  }
}
