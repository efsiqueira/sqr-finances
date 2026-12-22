import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["typeSelect", "typeRadio", "paymentMethodWrapper", "paymentMethodInput"]

  connect() {
    this.toggle()
  }

  currentValue() {
    if (this.hasTypeRadioTarget) {
      const checked = this.typeRadioTargets.find((el) => el.checked)
      if (checked) return checked.value
    }
    if (this.hasTypeSelectTarget) {
      return this.typeSelectTarget.value
    }
    return "expense"
  }

  toggle() {
    const isExpense = this.currentValue() === "expense"
    if (this.hasPaymentMethodWrapperTarget) {
      this.paymentMethodWrapperTarget.classList.toggle("hidden", !isExpense)
    }
    if (this.hasPaymentMethodInputTarget) {
      this.paymentMethodInputTargets.forEach((input) => {
        input.disabled = !isExpense
        if (!isExpense) {
          if (input.type === "radio") {
            input.checked = false
          } else {
            input.value = ""
          }
        }
      })
    }
  }
}
