import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "planRadio",
    "planCard",
    "newPlanBadge",
    "impactPanel",
    "fromPlanBadge",
    "toPlanBadge",
    "gainedSection",
    "gainedList",
    "lostSection",
    "lostList",
    "noDeltaNote",
    "customWarning",
    "customWarningBody",
    "reasonSection",
    "overridePanel",
    "disclosureButton",
    "overrideCheckbox",
    "featuresContainer",
    "featureCheckbox"
  ]

  static values = {
    plans: Object,
    currentPlanId: Number,
    hasCustomFeatures: Boolean,
    availableFeatures: Array,
    comingSoonFeatures: Array,
    featureLabels: Object,
    comingSoonLabel: String,
    customWarningTemplate: String
  }

  connect() {
    this.updateView()
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  toggleOverride() {
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  toggleDisclosure() {
    if (!this.hasOverridePanelTarget) return

    const isHidden = this.overridePanelTarget.classList.toggle("hidden")
    if (this.hasDisclosureButtonTarget) {
      this.disclosureButtonTarget.setAttribute("aria-expanded", String(!isHidden))
    }
  }

  onPlanChange() {
    this.updateView()
    if (this.hasOverrideCheckboxTarget && !this.overrideCheckboxTarget.checked) {
      this.syncWithCurrentPlan()
    }
  }

  updateView() {
    const selectedRadio = this.planRadioTargets.find((r) => r.checked)
    if (!selectedRadio) return

    const selectedId = String(selectedRadio.value)
    const currentId = String(this.currentPlanIdValue)
    const isChanging = selectedId !== currentId

    this.updatePlanCards(selectedId, currentId)
    this.updateImpactPreview(selectedId, currentId, isChanging)

    if (this.hasReasonSectionTarget) {
      const hasInlineError = Boolean(this.reasonSectionTarget.querySelector("[role='alert']"))
      this.reasonSectionTarget.classList.toggle("hidden", !isChanging && !hasInlineError)
    }
  }

  updatePlanCards(selectedId, currentId) {
    this.planCardTargets.forEach((card) => {
      const cardPlanId = String(card.dataset.planId)
      const isSelectedNew = cardPlanId === selectedId && cardPlanId !== currentId

      card.classList.toggle("border-brand-primary", isSelectedNew)
      card.classList.toggle("bg-brand-soft-bg/40", isSelectedNew)
      card.classList.toggle("border-border-default", !isSelectedNew)
      card.classList.toggle("bg-surface-card", !isSelectedNew)
    })

    this.newPlanBadgeTargets.forEach((badge) => {
      const badgePlanId = String(badge.dataset.planId)
      const show = badgePlanId === selectedId && badgePlanId !== currentId
      badge.classList.toggle("hidden", !show)
      badge.classList.toggle("inline-flex", show)
    })
  }

  updateImpactPreview(selectedId, currentId, isChanging) {
    if (!this.hasImpactPanelTarget) return

    this.impactPanelTarget.classList.toggle("hidden", !isChanging)
    if (!isChanging) return

    const fromPlan = this.planData(currentId)
    const toPlan = this.planData(selectedId)
    if (!fromPlan || !toPlan) return

    if (this.hasFromPlanBadgeTarget) {
      this.fromPlanBadgeTarget.textContent = fromPlan.name
    }
    if (this.hasToPlanBadgeTarget) {
      this.toPlanBadgeTarget.textContent = toPlan.name
    }

    const orderedKeys = this.hasAvailableFeaturesValue ? this.availableFeaturesValue : []
    const fromFeatures = fromPlan.features || []
    const toFeatures = toPlan.features || []

    const gained = orderedKeys.filter((key) => toFeatures.includes(key) && !fromFeatures.includes(key))
    const lost = orderedKeys.filter((key) => fromFeatures.includes(key) && !toFeatures.includes(key))

    this.renderDeltaList(this.gainedSectionTarget, this.gainedListTarget, gained, "gained")
    this.renderDeltaList(this.lostSectionTarget, this.lostListTarget, lost, "lost")

    if (this.hasNoDeltaNoteTarget) {
      this.noDeltaNoteTarget.classList.toggle("hidden", gained.length > 0 || lost.length > 0)
    }

    if (this.hasCustomWarningBodyTarget && this.hasCustomWarningTemplateValue) {
      this.customWarningBodyTarget.textContent = this.customWarningTemplateValue.replace("__PLAN__", toPlan.name)
    }
  }

  renderDeltaList(sectionEl, listEl, keys, kind) {
    if (!sectionEl || !listEl) return

    sectionEl.classList.toggle("hidden", keys.length === 0)
    listEl.replaceChildren()

    const comingSoonSet = new Set(this.hasComingSoonFeaturesValue ? this.comingSoonFeaturesValue : [])
    const labels = this.hasFeatureLabelsValue ? this.featureLabelsValue : {}

    keys.forEach((key) => {
      const li = document.createElement("li")
      li.className = "flex items-center gap-2 text-sm text-fg-primary"

      const marker = document.createElement("span")
      marker.setAttribute("aria-hidden", "true")
      if (kind === "gained") {
        marker.className = "w-5 h-5 rounded-full bg-positive-bg text-positive-fg inline-flex items-center justify-center text-xs font-bold shrink-0"
        marker.textContent = "+"
      } else {
        marker.className = "w-5 h-5 rounded-full bg-negative-bg text-negative-fg inline-flex items-center justify-center text-xs font-bold shrink-0"
        marker.textContent = "\u2212"
      }
      li.appendChild(marker)

      const label = document.createElement("span")
      label.className = "font-medium"
      label.textContent = labels[key] || key
      li.appendChild(label)

      if (comingSoonSet.has(key) && this.hasComingSoonLabelValue) {
        const tag = document.createElement("span")
        tag.className = "inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-medium bg-surface-subtle text-fg-secondary border border-border-default"
        tag.textContent = this.comingSoonLabelValue
        li.appendChild(tag)
      }

      listEl.appendChild(li)
    })
  }

  syncWithCurrentPlan() {
    const selectedRadio = this.planRadioTargets.find((r) => r.checked)
    if (!selectedRadio) return

    const plan = this.planData(selectedRadio.value)
    const planFeatures = plan ? (plan.features || []) : []

    this.featureCheckboxTargets.forEach((cb) => {
      const key = cb.dataset.featureKey
      cb.checked = planFeatures.includes(key)
    })
  }

  planData(planId) {
    const entry = this.plansValue[String(planId)]
    if (!entry) return null
    if (Array.isArray(entry)) {
      return { id: planId, name: "", features: entry }
    }
    return entry
  }
}
