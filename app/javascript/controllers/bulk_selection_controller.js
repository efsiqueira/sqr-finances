import { Controller } from "@hotwired/stimulus"
import { openLayer } from "keyboard/layers"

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
    "paymentSelect",
    "announcer"
  ]

  initialize() {
    this.selectedIds = new Set()
    this.listening = false
  }

  connect() {
    this.listening = true
    // Ponto de partida do intervalo (Shift). Filtro, página e período recriam
    // a lista, então ele zera junto com o controller.
    this.anchorId = null
    // Na captura as camadas ainda estão abertas: um Esc fecha uma camada só
    this.clearOnEscape = this.clearOnEscape.bind(this)
    document.addEventListener("keydown", this.clearOnEscape, true)
    this.syncPaymentMethodState()
    this.updateUI()
  }

  disconnect() {
    this.listening = false
    document.removeEventListener("keydown", this.clearOnEscape, true)
    this.toggleFabVisibility(false)
  }

  // Linha renomeada volta do servidor desmarcada: remarca e confere o contador
  checkboxTargetConnected(checkbox) {
    if (!this.listening) return

    if (this.selectedIds.has(checkbox.value)) checkbox.checked = true
    this.updateUI({ remember: false })
  }

  checkboxTargetDisconnected() {
    if (this.listening) this.updateUI({ remember: false })
  }

  toggleAll(event) {
    const checked = event.target.checked
    this.anchorId = null
    this.checkboxTargets.forEach((checkbox) => {
      checkbox.checked = checked
    })
    this.updateUI()
  }

  toggleOne(event) {
    this.applySelection(event.currentTarget, event.shiftKey)
  }

  // Shift + Espaço é tratado aqui: o clique gerado pelo teclado não garante shiftKey
  toggleWithKeyboard(event) {
    if (event.key !== " " || !event.shiftKey) return

    event.preventDefault()
    this.spaceHandled = true
    if (event.repeat) return

    const checkbox = event.currentTarget
    checkbox.checked = !checkbox.checked
    this.applySelection(checkbox, true)
  }

  // O Firefox dispara o clique da barra de espaço no keyup
  releaseSpace(event) {
    if (event.key !== " " || !this.spaceHandled) return

    event.preventDefault()
    this.spaceHandled = false
  }

  // Shift + Clique na área livre ou no título da linha
  selectFromRow(event) {
    const checkbox = this.rangeCheckboxFor(event)
    if (!checkbox) return

    checkbox.checked = !checkbox.checked
    this.applySelection(checkbox, true)
  }

  // Impede que o Shift + Clique selecione texto e leva o foco à caixa da linha
  prepareRangeClick(event) {
    if (event.button !== 0 || !event.shiftKey) return

    const onCheckbox = event.target.matches('input[type="checkbox"]')
    const checkbox = onCheckbox ? event.target : this.rangeCheckboxFor(event)
    if (!checkbox) return

    event.preventDefault()
    checkbox.focus({ preventScroll: true })
  }

  rangeCheckboxFor(event) {
    if (!event.shiftKey) return null

    const isTitle = event.target.closest("[data-range-title]")
    if (!isTitle && event.target.closest("a, button, input, select, textarea, label, form, .ui-popover")) return null

    return this.checkboxTargets.find((checkbox) => event.currentTarget.contains(checkbox))
  }

  // O intervalo segue a ordem do DOM e assume o estado do item clicado
  applySelection(clicked, extend) {
    const boxes = this.checkboxTargets
    const anchor = extend ? boxes.findIndex((checkbox) => checkbox.value === this.anchorId) : -1

    if (anchor >= 0) {
      const end = boxes.indexOf(clicked)
      boxes.slice(Math.min(anchor, end), Math.max(anchor, end) + 1).forEach((checkbox) => {
        checkbox.checked = clicked.checked
      })
    }

    this.anchorId = clicked.value
    this.updateUI()
    if (anchor >= 0) this.announceSelection()
  }

  announceSelection() {
    if (!this.hasAnnouncerTarget) return

    const region = this.announcerTarget
    const selected = this.checkboxTargets.filter((checkbox) => checkbox.checked)
    const template = selected.length === 1 ? region.dataset.one : region.dataset.other
    const amount = this.formatSignedCurrency(this.netTotal(selected)).replace(/^- /, `${region.dataset.minus} `)

    region.textContent = template.replace("{count}", selected.length).replace("{amount}", amount)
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
    this.anchorId = null
    this.checkboxTargets.forEach((checkbox) => {
      checkbox.checked = false
    })
    this.selectAllTargets.forEach((selectAll) => {
      selectAll.checked = false
      selectAll.indeterminate = false
    })
    if (this.hasTypeSelectTarget) {
      this.typeSelectTarget.value = ""
    }
    if (this.hasPaymentSelectTarget) {
      this.paymentSelectTarget.value = ""
      this.paymentSelectTarget.disabled = false
    }
    this.updateUI()
  }

  // A seleção é a última camada (PRD-003 §3.2)
  clearOnEscape(event) {
    if (event.key !== "Escape" || event.defaultPrevented || event.repeat || event.isComposing) return

    const selected = this.checkboxTargets.filter((checkbox) => checkbox.checked)
    if (selected.length === 0 || openLayer()) return

    event.preventDefault()
    const focusWasInDock = this.hasDockTarget && this.dockTarget.contains(document.activeElement)
    this.clear()
    if (focusWasInDock) selected[0].focus()
    if (this.hasAnnouncerTarget) this.announcerTarget.textContent = this.announcerTarget.dataset.cleared
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.clear()
    }
  }

  // Na troca de linha a lista muda antes de a nova caixa chegar: não esquece
  updateUI({ remember = true } = {}) {
    const totalBoxes = this.checkboxTargets.length
    const selected = this.checkboxTargets.filter((checkbox) => checkbox.checked)
    const count = selected.length

    // Sem apagar, um segundo "Seleção limpa" não seria anunciado
    if (count > 0 && this.hasAnnouncerTarget && this.announcerTarget.textContent === this.announcerTarget.dataset.cleared) {
      this.announcerTarget.textContent = ""
    }

    this.selectAllTargets.forEach((selectAll) => {
      selectAll.checked = totalBoxes > 0 && count === totalBoxes
      selectAll.indeterminate = count > 0 && count < totalBoxes
    })

    if (this.hasDockTarget) {
      this.dockTarget.classList.toggle("hidden", count === 0)
    }
    this.toggleFabVisibility(count > 0)

    if (this.hasCountTarget) {
      const isEn = document.documentElement.lang === "en"
      if (isEn) {
        this.countTarget.textContent = count === 1 ? "1 selected" : `${count} selected`
      } else {
        this.countTarget.textContent = count === 1 ? "1 selecionado" : `${count} selecionados`
      }
    }

    if (this.hasTotalTarget) {
      this.totalTarget.textContent = this.formatSignedCurrency(this.netTotal(selected))
    }

    const ids = selected.map((checkbox) => checkbox.value)
    if (remember) this.selectedIds = new Set(ids)
    this.syncHiddenIds(this.hasUpdateIdsTarget ? this.updateIdsTarget : null, ids)
    this.syncHiddenIds(this.hasDestroyIdsTarget ? this.destroyIdsTarget : null, ids)
  }

  netTotal(selected) {
    return selected.reduce((sum, checkbox) => {
      const amount = Number.parseFloat(checkbox.dataset.amount || "0")
      const isIncome = checkbox.dataset.transactionType === "income"
      return sum + (isIncome ? amount : -amount)
    }, 0)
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
