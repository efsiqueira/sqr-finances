import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["typeSelect", "paymentMethodWrapper", "paymentMethodInput"]

  connect() {
    this.toggle()
  }

  toggle() {
    const isExpense = this.typeSelectTarget.value === "expense"
    this.paymentMethodWrapperTarget.classList.toggle("hidden", !isExpense)
    this.paymentMethodInputTarget.disabled = !isExpense
    if (!isExpense) {
      this.paymentMethodInputTarget.value = ""
    }
  }
}
