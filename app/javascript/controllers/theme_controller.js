import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sunIcon", "moonIcon"]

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
      if (isDark) {
        this.sunIconTarget.classList.remove("hidden")
        this.moonIconTarget.classList.add("hidden")
        this.element.setAttribute("title", "Alternar para modo claro")
        this.element.setAttribute("aria-label", "Alternar para modo claro")
      } else {
        this.sunIconTarget.classList.add("hidden")
        this.moonIconTarget.classList.remove("hidden")
        this.element.setAttribute("title", "Alternar para modo escuro")
        this.element.setAttribute("aria-label", "Alternar para modo escuro")
      }
    }
  }
}
