import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "selectAll",
    "checkbox",
    "dock",
    "count",
    "total",
    "updateIds",
    "destroyIds",
    "typeSelect",
    "paymentSelect"
  ]

  connect() {
    this.syncPaymentMethodState()
    this.updateUI()
  }

  disconnect() {
    this.toggleFabVisibility(false)
  }

  toggleAll(event) {
    const checked = event.target.checked
    this.checkboxTargets.forEach((checkbox) => {
      checkbox.checked = checked
    })
    this.updateUI()
  }

  toggleOne() {
    this.updateUI()
  }

  syncPaymentMethodState() {
    if (!this.hasTypeSelectTarget || !this.hasPaymentSelectTarget) return

    const isIncome = this.typeSelectTarget.value === "income"
    if (isIncome) {
      this.paymentSelectTarget.value = ""
    }
    this.paymentSelectTarget.disabled = isIncome
  }

  clear() {
    this.checkboxTargets.forEach((checkbox) => {
      checkbox.checked = false
    })
    if (this.hasSelectAllTarget) {
      this.selectAllTarget.checked = false
      this.selectAllTarget.indeterminate = false
    }
    if (this.hasTypeSelectTarget) {
      this.typeSelectTarget.value = ""
    }
    if (this.hasPaymentSelectTarget) {
      this.paymentSelectTarget.value = ""
      this.paymentSelectTarget.disabled = false
    }
    this.updateUI()
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.clear()
    }
  }

  updateUI() {
    const totalBoxes = this.checkboxTargets.length
    const selected = this.checkboxTargets.filter((checkbox) => checkbox.checked)
    const count = selected.length

    if (this.hasSelectAllTarget) {
      this.selectAllTarget.checked = totalBoxes > 0 && count === totalBoxes
      this.selectAllTarget.indeterminate = count > 0 && count < totalBoxes
    }

    if (this.hasDockTarget) {
      this.dockTarget.classList.toggle("hidden", count === 0)
    }
    this.toggleFabVisibility(count > 0)

    const netTotal = selected.reduce((sum, checkbox) => {
      const amount = Number.parseFloat(checkbox.dataset.amount || "0")
      const isIncome = checkbox.dataset.transactionType === "income"
      return sum + (isIncome ? amount : -amount)
    }, 0)

    if (this.hasCountTarget) {
      const isEn = document.documentElement.lang === "en"
      if (isEn) {
        this.countTarget.textContent = count === 1 ? "1 selected" : `${count} selected`
      } else {
        this.countTarget.textContent = count === 1 ? "1 selecionado" : `${count} selecionados`
      }
    }

    if (this.hasTotalTarget) {
      this.totalTarget.textContent = this.formatSignedCurrency(netTotal)
    }

    const ids = selected.map((checkbox) => checkbox.value)
    this.syncHiddenIds(this.hasUpdateIdsTarget ? this.updateIdsTarget : null, ids)
    this.syncHiddenIds(this.hasDestroyIdsTarget ? this.destroyIdsTarget : null, ids)
  }

  toggleFabVisibility(hidden) {
    const fab = document.querySelector('.fab-bottom-offset[data-drawer-trigger-target-id-value="transaction_drawer_container"]')
    if (!fab) return

    fab.classList.toggle("hidden", hidden)
    fab.classList.toggle("inline-flex", !hidden)
    fab.setAttribute("aria-hidden", hidden ? "true" : "false")
    if (hidden) {
      fab.setAttribute("tabindex", "-1")
    } else {
      fab.removeAttribute("tabindex")
    }
  }

  syncHiddenIds(container, ids) {
    if (!container) return
    container.innerHTML = ""
    ids.forEach((id) => {
      const input = document.createElement("input")
      input.type = "hidden"
      input.name = "transaction_ids[]"
      input.value = id
      container.appendChild(input)
    })
  }

  formatSignedCurrency(value) {
    const isEn = document.documentElement.lang === "en"
    const absValue = Math.abs(value)
    const formatted = absValue.toLocaleString(isEn ? "en-US" : "pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })
    const prefix = isEn ? "$ " : "R$ "
    if (value < 0) return `- ${prefix}${formatted}`
    if (value > 0) return `+ ${prefix}${formatted}`
    return `${prefix}${formatted}`
  }
}
