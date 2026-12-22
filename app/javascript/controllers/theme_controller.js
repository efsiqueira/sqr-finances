import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sunIcon", "moonIcon"]
  static values = {
    lightTitle: { type: String, default: "" },
    darkTitle: { type: String, default: "" }
  }

  connect() {
    this.handleThemeChanged = this.syncState.bind(this)
    document.addEventListener("theme:changed", this.handleThemeChanged)
    this.syncState()
  }

  disconnect() {
    document.removeEventListener("theme:changed", this.handleThemeChanged)
  }

  toggle() {
    const isDark = document.documentElement.classList.toggle("dark")
    const theme = isDark ? "dark" : "light"
    localStorage.setItem("sqr_theme", theme)
    document.dispatchEvent(new CustomEvent("theme:changed", { detail: { theme } }))
  }

  syncState() {
    const isDark = document.documentElement.classList.contains("dark")
    const isEnglish = document.documentElement.lang === "en"
    const label = isDark
      ? ((this.hasLightTitleValue && this.lightTitleValue.length > 0)
        ? this.lightTitleValue
        : (isEnglish ? "Switch to light mode" : "Alternar para modo claro"))
      : ((this.hasDarkTitleValue && this.darkTitleValue.length > 0)
        ? this.darkTitleValue
        : (isEnglish ? "Switch to dark mode" : "Alternar para modo escuro"))

    this.element.setAttribute("title", label)
    this.element.setAttribute("aria-label", label)
    this.element.setAttribute("aria-pressed", String(isDark))
  }
}
