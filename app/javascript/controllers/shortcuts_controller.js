import { Controller } from "@hotwired/stimulus"
import { isVisible, openLayer } from "keyboard/layers"

const STORAGE_KEY = "sqr_shortcuts_single_key"
const NON_TYPING_INPUTS = ["button", "checkbox", "radio", "reset", "submit"]

// Despachante global dos atalhos de uma tecla e janela de ajuda (TS-005).
// N e / agem sobre o primeiro elemento visível com data-shortcut-key.
export default class extends Controller {
  static targets = ["dialog", "toggle"]

  connect() {
    this.opener = null
    this.handleKeydown = this.handleKeydown.bind(this)
    this.handleBeforeCache = this.handleBeforeCache.bind(this)
    this.handleStorage = this.handleStorage.bind(this)

    document.addEventListener("keydown", this.handleKeydown)
    document.addEventListener("turbo:before-cache", this.handleBeforeCache)
    window.addEventListener("storage", this.handleStorage)
    this.applyPreference(this.storedPreference())
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown)
    document.removeEventListener("turbo:before-cache", this.handleBeforeCache)
    window.removeEventListener("storage", this.handleStorage)
  }

  open(event) {
    if (!this.hasDialogTarget || this.dialogTarget.open) return

    // Item de menu some ao fechar o menu: o foco volta para o botão que o abriu
    const menuButton = event?.currentTarget?.closest?.('[data-controller~="dropdown"]')
      ?.querySelector('[data-dropdown-target="button"]')
    this.opener = menuButton || event?.currentTarget || document.activeElement

    this.applyPreference(this.storedPreference())
    // O <dialog> guarda o foco atual para devolvê-lo ao fechar
    if (menuButton) menuButton.focus({ preventScroll: true })
    this.dialogTarget.showModal()
    document.body.classList.add("overflow-hidden")
  }

  close() {
    if (this.hasDialogTarget && this.dialogTarget.open) this.dialogTarget.close()
  }

  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  // Evento "close" do <dialog>: cobre Esc, botão fechar e clique fora
  closed() {
    document.body.classList.remove("overflow-hidden")
    const opener = this.opener
    this.opener = null
    if (opener?.isConnected && opener !== document.body) opener.focus({ preventScroll: true })
  }

  // O <dialog> nativo deixa o Tab sair para a barra do navegador: dá a volta
  keepFocus(event) {
    if (event.key !== "Tab") return

    const focusables = Array.from(this.dialogTarget.querySelectorAll("button")).filter(isVisible)
    const edge = event.shiftKey ? focusables[0] : focusables.at(-1)
    if (document.activeElement !== edge) return

    event.preventDefault()
    ;(event.shiftKey ? focusables.at(-1) : focusables[0]).focus()
  }

  toggleSingleKey() {
    const next = this.storedPreference() === "off" ? "on" : "off"
    try {
      localStorage.setItem(STORAGE_KEY, next)
    } catch {
      // Armazenamento bloqueado: a escolha vale só até recarregar
    }
    this.applyPreference(next)
  }

  handleKeydown(event) {
    const key = event.key.toLowerCase()
    if (!["n", "/", "?"].includes(key)) return
    if (this.isBlocked(event)) return

    if (key === "?") {
      event.preventDefault()
      this.open()
      return
    }

    const target = Array.from(document.querySelectorAll(`[data-shortcut-key="${key}"]`)).find(isVisible)
    if (!target) return

    event.preventDefault()
    if (target.matches("input, textarea")) {
      target.focus({ preventScroll: true })
      target.select()
      // Em tela estreita o campo pode estar "visível" atrás do topo ou do menu inferior
      target.scrollIntoView({ block: "center" })
    } else {
      target.focus()
      target.click()
    }
  }

  isBlocked(event) {
    if (event.defaultPrevented || event.repeat || event.isComposing) return true
    // No Windows, AltGr chega como Ctrl+Alt
    const altGraph = event.getModifierState("AltGraph")
    if (event.metaKey || (!altGraph && (event.ctrlKey || event.altKey))) return true
    if (document.documentElement.classList.contains("shortcuts-off")) return true

    return openLayer() !== null || this.isTyping(event.target)
  }

  isTyping(element) {
    if (!(element instanceof HTMLElement)) return false
    if (element.isContentEditable || element.matches('textarea, select, [aria-haspopup="listbox"]')) return true

    return element.matches("input") && !NON_TYPING_INPUTS.includes(element.type)
  }

  storedPreference() {
    try {
      return localStorage.getItem(STORAGE_KEY) === "off" ? "off" : "on"
    } catch {
      return document.documentElement.classList.contains("shortcuts-off") ? "off" : "on"
    }
  }

  applyPreference(preference) {
    document.documentElement.classList.toggle("shortcuts-off", preference === "off")
    if (this.hasToggleTarget) this.toggleTarget.setAttribute("aria-checked", String(preference !== "off"))
  }

  handleStorage(event) {
    if (event.key === STORAGE_KEY) this.applyPreference(this.storedPreference())
  }

  handleBeforeCache() {
    this.opener = null
    this.close()
    document.body.classList.remove("overflow-hidden")
  }
}
