import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["planRadio", "overrideCheckbox", "featuresContainer", "featureCheckbox"]
  static values = { plans: Object }

  connect() {
    // If not overriding, ensure displayed features match the selected plan
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  toggleOverride() {
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  onPlanChange() {
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  syncWithCurrentPlan() {
    const selectedRadio = this.planRadioTargets.find((r) => r.checked)
    if (!selectedRadio) return

    const planId = selectedRadio.value
    const planFeatures = this.plansValue[planId] || []

    this.featureCheckboxTargets.forEach((cb) => {
      const key = cb.dataset.featureKey
      cb.checked = planFeatures.includes(key)
    })
  }
}
