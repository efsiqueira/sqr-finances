import { Controller } from "@hotwired/stimulus"
import flatpickr from "flatpickr"

const Portuguese = {
  weekdays: {
    shorthand: ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"],
    longhand: [
      "Domingo",
      "Segunda-feira",
      "Terça-feira",
      "Quarta-feira",
      "Quinta-feira",
      "Sexta-feira",
      "Sábado"
    ]
  },
  months: {
    shorthand: [
      "Jan",
      "Fev",
      "Mar",
      "Abr",
      "Mai",
      "Jun",
      "Jul",
      "Ago",
      "Set",
      "Out",
      "Nov",
      "Dez"
    ],
    longhand: [
      "Janeiro",
      "Fevereiro",
      "Março",
      "Abril",
      "Maio",
      "Junho",
      "Julho",
      "Agosto",
      "Setembro",
      "Outubro",
      "Novembro",
      "Dezembro"
    ]
  },
  rangeSeparator: " até ",
  time_24hr: true
}

export default class extends Controller {
  connect() {
    this.closeOnEscape = this.handleEscape.bind(this)
    document.addEventListener("keydown", this.closeOnEscape)
    const isEnglish = document.documentElement.lang === "en"
    this.fp = flatpickr(this.element, {
      locale: isEnglish ? "default" : Portuguese,
      dateFormat: "Y-m-d",
      altInput: true,
      altFormat: isEnglish ? "m/d/Y" : "d/m/Y",
      altInputClass: this.element.className,
      disableMobile: true,
      allowInput: true,
      onOpen: () => {
        document.dispatchEvent(new CustomEvent("custom-select:opened", { detail: { target: null } }))
      },
      nextArrow: `<svg class="w-4 h-4 text-slate-600 dark:text-slate-300" fill="none" viewBox="0 0 24 24" stroke-width="2.5" stroke="currentColor"><path stroke-linecap="round" stroke-linejoin="round" d="m8.25 4.5 7.5 7.5-7.5 7.5" /></svg>`,
      prevArrow: `<svg class="w-4 h-4 text-slate-600 dark:text-slate-300" fill="none" viewBox="0 0 24 24" stroke-width="2.5" stroke="currentColor"><path stroke-linecap="round" stroke-linejoin="round" d="M15.75 19.5 8.25 12l7.5-7.5" /></svg>`
    })
  }

  disconnect() {
    document.removeEventListener("keydown", this.closeOnEscape)
    if (this.fp) {
      this.fp.destroy()
    }
  }

  // Com digitação liberada (allowInput), o flatpickr não fecha no Esc sozinho
  handleEscape(event) {
    if (event.key !== "Escape" || event.defaultPrevented || event.isComposing || !this.fp?.isOpen) return

    event.preventDefault()
    if (this.fp.calendarContainer.contains(document.activeElement)) this.fp.altInput.focus()
    this.fp.close()
  }
}
