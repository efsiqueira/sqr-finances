import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sunIcon", "moonIcon"]
  static values = {
    lightTitle: { type: String, default: "" },
    darkTitle: { type: String, default: "" }
  }

  connect() {
    this.updateIcons()
  }

  toggle() {
    const isDark = document.documentElement.classList.toggle("dark")
    const theme = isDark ? "dark" : "light"
    localStorage.setItem("sqr_theme", theme)
    this.updateIcons()
  }

  updateIcons() {
    const isDark = document.documentElement.classList.contains("dark")

    if (this.hasSunIconTarget && this.hasMoonIconTarget) {
      const isEnglish = document.documentElement.lang === "en"
      if (isDark) {
        this.sunIconTarget.classList.remove("hidden")
        this.moonIconTarget.classList.add("hidden")
        const label = (this.hasLightTitleValue && this.lightTitleValue.length > 0)
          ? this.lightTitleValue
          : (isEnglish ? "Switch to light mode" : "Alternar para modo claro")
        this.element.setAttribute("title", label)
        this.element.setAttribute("aria-label", label)
      } else {
        this.sunIconTarget.classList.add("hidden")
        this.moonIconTarget.classList.remove("hidden")
        const label = (this.hasDarkTitleValue && this.darkTitleValue.length > 0)
          ? this.darkTitleValue
          : (isEnglish ? "Switch to dark mode" : "Alternar para modo escuro")
        this.element.setAttribute("title", label)
        this.element.setAttribute("aria-label", label)
      }
    }
  }
}
