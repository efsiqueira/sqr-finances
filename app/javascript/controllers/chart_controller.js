import { Controller } from "@hotwired/stimulus"
import Chart from "chart.js"

export default class extends Controller {
  static targets = ["canvas"]
  static values = {
    type: String,
    data: Object,
    options: { type: Object, default: {} }
  }

  connect() {
    this.renderChart()
    this.observeThemeChanges()
  }

  disconnect() {
    if (this.themeObserver) {
      this.themeObserver.disconnect()
      this.themeObserver = null
    }
    if (this.chart) {
      this.chart.destroy()
      this.chart = null
    }
  }

  renderChart() {
    if (!this.hasCanvasTarget || !this.hasTypeValue || !this.hasDataValue) return

    const config = this.buildConfig()

    if (this.chart) {
      this.chart.destroy()
    }

    this.chart = new Chart(this.canvasTarget, config)
  }

  observeThemeChanges() {
    this.themeObserver = new MutationObserver((mutations) => {
      for (const mutation of mutations) {
        if (mutation.attributeName === "class") {
          this.applyThemeColors()
          break
        }
      }
    })

    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["class"]
    })
  }

  applyThemeColors() {
    if (!this.chart) return

    const theme = this.getThemePalette()

    if (this.typeValue === "doughnut") {
      this.chart.data.datasets.forEach((dataset) => {
        dataset.borderColor = theme.doughnutBorder
        if (Array.isArray(dataset.colorTokens) && dataset.colorTokens.length > 0) {
          dataset.backgroundColor = dataset.colorTokens.map((token, idx) => {
            const fallback = Array.isArray(dataset.backgroundColor) ? dataset.backgroundColor[idx] : "#64748B"
            return this.readToken(token, fallback)
          })
        }
      })
    } else {
      if (this.chart.data.datasets[0]) {
        this.chart.data.datasets[0].backgroundColor = theme.positiveColor
        this.chart.data.datasets[0].hoverBackgroundColor = theme.positiveHover
      }
      if (this.chart.data.datasets[1]) {
        this.chart.data.datasets[1].backgroundColor = theme.negativeColor
        this.chart.data.datasets[1].hoverBackgroundColor = theme.negativeHover
      }
      if (this.chart.options.scales) {
        if (this.chart.options.scales.x) {
          this.chart.options.scales.x.grid.color = theme.gridColor
          this.chart.options.scales.x.ticks.color = theme.textColor
        }
        if (this.chart.options.scales.y) {
          this.chart.options.scales.y.grid.color = theme.gridColor
          this.chart.options.scales.y.ticks.color = theme.textColor
        }
      }
    }

    if (this.chart.options.plugins && this.chart.options.plugins.tooltip) {
      this.chart.options.plugins.tooltip.backgroundColor = theme.tooltipBg
      this.chart.options.plugins.tooltip.titleColor = theme.tooltipTitle
      this.chart.options.plugins.tooltip.bodyColor = theme.tooltipBody
      this.chart.options.plugins.tooltip.borderColor = theme.tooltipBorder
    }

    this.chart.update()
  }

  readToken(name, fallback) {
    const val = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
    return val || fallback
  }

  getThemePalette() {
    const isDark = document.documentElement.classList.contains("dark")
    return {
      textColor: this.readToken("--fg-muted", isDark ? "#94A3B8" : "#64748B"),
      gridColor: this.readToken("--border-subtle", isDark ? "#1B273D" : "#E8EEF6"),
      doughnutBorder: this.readToken("--surface-card", isDark ? "#101725" : "#FFFFFF"),
      tooltipBg: this.readToken("--dock-bg", isDark ? "#16284A" : "#0F1E3A"),
      tooltipTitle: this.readToken("--dock-ink", "#F8FAFC"),
      tooltipBody: isDark ? "#CBD5E1" : "#E2E8F0",
      tooltipBorder: this.readToken("--border-strong", isDark ? "#314363" : "#C1CEE0"),
      positiveColor: this.readToken("--chart-income", isDark ? "#34D399" : "#16A34A"),
      positiveHover: isDark ? "#10B981" : "#15803D",
      negativeColor: this.readToken("--chart-expense", isDark ? "#F27979" : "#DC4C4C"),
      negativeHover: isDark ? "#EF4444" : "#C53030",
      fontFamily: this.readToken("--font-ui", "'Manrope', sans-serif")
    }
  }

  buildConfig() {
    const theme = this.getThemePalette()
    const chartData = JSON.parse(JSON.stringify(this.dataValue))

    if (this.typeValue === "doughnut") {
      chartData.datasets.forEach((dataset) => {
        dataset.borderColor = theme.doughnutBorder
        if (Array.isArray(dataset.colorTokens) && dataset.colorTokens.length > 0) {
          dataset.backgroundColor = dataset.colorTokens.map((token, idx) => {
            const fallback = Array.isArray(dataset.backgroundColor) ? dataset.backgroundColor[idx] : "#64748B"
            return this.readToken(token, fallback)
          })
        }
      })

      return {
        type: "doughnut",
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: "77%",
          plugins: {
            legend: { display: false },
            tooltip: {
              enabled: true,
              backgroundColor: theme.tooltipBg,
              titleColor: theme.tooltipTitle,
              bodyColor: theme.tooltipBody,
              borderColor: theme.tooltipBorder,
              borderWidth: 1,
              padding: 10,
              cornerRadius: 10,
              titleFont: { family: theme.fontFamily, weight: "700" },
              bodyFont: { family: theme.fontFamily },
              callbacks: {
                label: (context) => {
                  const label = context.label || ""
                  const value = context.raw || 0
                  const total = context.dataset.data.reduce((a, b) => a + b, 0)
                  const rawPct = total > 0 ? (value / total) * 100 : 0
                  const isEn = document.documentElement.lang === "en"
                  const percentage = value > 0 && rawPct < 0.1
                    ? (isEn ? "< 0.1%" : "< 0,1%")
                    : `${isEn ? rawPct.toFixed(1) : rawPct.toFixed(1).replace(".", ",")}%`
                  return ` ${label}: ${this.formatCurrency(value)} (${percentage})`
                }
              }
            }
          },
          ...this.optionsValue
        }
      }
    }

    if (chartData.datasets[0]) {
      chartData.datasets[0].backgroundColor = theme.positiveColor
      chartData.datasets[0].hoverBackgroundColor = theme.positiveHover
    }
    if (chartData.datasets[1]) {
      chartData.datasets[1].backgroundColor = theme.negativeColor
      chartData.datasets[1].hoverBackgroundColor = theme.negativeHover
    }

    return {
      type: "bar",
      data: chartData,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: "index",
          intersect: false
        },
        plugins: {
          legend: { display: false },
          tooltip: {
            enabled: true,
            backgroundColor: theme.tooltipBg,
            titleColor: theme.tooltipTitle,
            bodyColor: theme.tooltipBody,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 10,
            cornerRadius: 10,
            titleFont: { family: theme.fontFamily, weight: "700" },
            bodyFont: { family: theme.fontFamily },
            callbacks: {
              label: (context) => {
                const label = context.dataset.label || ""
                const value = context.parsed.y !== undefined ? context.parsed.y : context.raw
                return ` ${label}: ${this.formatCurrency(value)}`
              }
            }
          }
        },
        scales: {
          x: {
            grid: {
              color: theme.gridColor,
              drawBorder: false
            },
            ticks: {
              color: theme.textColor,
              font: { family: theme.fontFamily, size: 12, weight: "500" },
              maxRotation: 0,
              autoSkip: true,
              maxTicksLimit: 12
            }
          },
          y: {
            grid: {
              color: theme.gridColor,
              drawBorder: false
            },
            ticks: {
              color: theme.textColor,
              font: { family: theme.fontFamily, size: 12, weight: "500" },
              callback: (value) => this.formatCompactCurrency(value)
            },
            beginAtZero: true
          }
        },
        ...this.optionsValue
      }
    }
  }

  formatCurrency(value) {
    const isEn = document.documentElement.lang === "en"
    const formatted = Number(value || 0).toLocaleString(isEn ? "en-US" : "pt-BR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })
    return isEn ? `$ ${formatted}` : `R$ ${formatted}`
  }

  formatCompactCurrency(value) {
    const isEn = document.documentElement.lang === "en"
    const num = Number(value || 0)
    if (Math.abs(num) >= 1_000_000) {
      return (isEn ? "$" : "R$ ") + (num / 1_000_000).toFixed(1) + "M"
    }
    if (Math.abs(num) >= 1_000) {
      return (isEn ? "$" : "R$ ") + (num / 1_000).toFixed(0) + "k"
    }
    return (isEn ? "$" : "R$ ") + num.toFixed(0)
  }
}
