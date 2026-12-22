import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    targetId: String
  }

  open() {
    document.dispatchEvent(new CustomEvent("drawer:open", {
      detail: {
        id: this.targetIdValue,
        triggerElement: this.element
      }
    }))
  }
}
