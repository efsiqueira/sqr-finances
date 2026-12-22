import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["trigger", "panel"]

  toggle() {
    if (!this.hasPanelTarget) return
    const isHidden = this.panelTarget.classList.contains("hidden")
    this.panelTarget.classList.toggle("hidden", !isHidden)
    if (this.hasTriggerTarget) {
      this.triggerTarget.setAttribute("aria-expanded", isHidden ? "true" : "false")
    }
  }
}
