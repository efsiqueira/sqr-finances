import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "label", "menu", "input", "chevron", "option"]

  connect() {
    this.closeHandler = this.closeOnOutsideClick.bind(this)
    this.keydownHandler = this.handleKeydown.bind(this)
    this.otherSelectOpenedHandler = (event) => {
      if (event.detail?.target !== this) {
        this.close()
      }
    }

    document.addEventListener("click", this.closeHandler)
    document.addEventListener("keydown", this.keydownHandler)
    document.addEventListener("custom-select:opened", this.otherSelectOpenedHandler)

    // Sincroniza estado inicial se o input já tiver valor
    this.syncInitialState()
  }

  disconnect() {
    document.removeEventListener("click", this.closeHandler)
    document.removeEventListener("keydown", this.keydownHandler)
    document.removeEventListener("custom-select:opened", this.otherSelectOpenedHandler)
  }

  syncInitialState() {
    if (!this.hasInputTarget || !this.hasOptionTarget) return
    const currentValue = this.inputTarget.value
    const matchedOption = this.optionTargets.find(opt => opt.dataset.value === currentValue)
    if (matchedOption && this.hasLabelTarget) {
      this.labelTarget.textContent = matchedOption.dataset.label
      this.updateSelectedStyles(currentValue)
    }
  }

  toggle(event) {
    event?.preventDefault()
    event?.stopPropagation()
    if (this.inputTarget?.disabled) return

    if (this.menuTarget.classList.contains("hidden")) {
      this.open()
    } else {
      this.close()
    }
  }

  open() {
    // Fecha qualquer outro select aberto e qualquer calendário flatpickr
    document.dispatchEvent(new CustomEvent("custom-select:opened", { detail: { target: this } }))
    document.querySelectorAll(".flatpickr-calendar.open").forEach(cal => {
      cal._flatpickr?.close()
    })

    this.menuTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")
    if (this.hasChevronTarget) {
      this.chevronTarget.classList.add("rotate-180")
    }
  }

  close() {
    this.menuTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
    if (this.hasChevronTarget) {
      this.chevronTarget.classList.remove("rotate-180")
    }
  }

  closeOnOutsideClick(event) {
    if (!this.element.contains(event.target)) {
      this.close()
    }
  }

  handleKeydown(event) {
    if (event.key !== "Escape" || event.defaultPrevented || this.menuTarget.classList.contains("hidden")) return

    event.preventDefault()
    this.close()
    this.buttonTarget.focus({ preventScroll: true })
  }

  select(event) {
    event.preventDefault()
    event.stopPropagation()
    const option = event.currentTarget
    const value = option.dataset.value
    const label = option.dataset.label

    this.inputTarget.value = value
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = label
    }

    this.updateSelectedStyles(value)

    // Dispara evento de change para controllers ouvintes (ex: transaction-type)
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))

    this.close()
  }

  updateSelectedStyles(selectedValue) {
    this.optionTargets.forEach(opt => {
      const isSelected = opt.dataset.value === selectedValue
      opt.setAttribute("aria-selected", isSelected ? "true" : "false")
      const checkIcon = opt.querySelector(".check-icon")
      if (checkIcon) {
        checkIcon.classList.toggle("hidden", !isSelected)
      }
      if (isSelected) {
        opt.classList.add("bg-blue-50", "dark:bg-blue-950/60", "text-blue-600", "dark:text-blue-400", "font-semibold")
        opt.classList.remove("text-slate-700", "dark:text-slate-200")
      } else {
        opt.classList.remove("bg-blue-50", "dark:bg-blue-950/60", "text-blue-600", "dark:text-blue-400", "font-semibold")
        opt.classList.add("text-slate-700", "dark:text-slate-200")
      }
    })
  }
}
