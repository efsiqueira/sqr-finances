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

    const isDark = document.documentElement.classList.contains("dark")
    const config = this.buildConfig(isDark)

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

    const isDark = document.documentElement.classList.contains("dark")
    const theme = this.getThemePalette(isDark)

    if (this.typeValue === "doughnut") {
      this.chart.data.datasets.forEach((dataset) => {
        dataset.borderColor = theme.doughnutBorder
      })
    } else if (this.chart.options.scales) {
      if (this.chart.options.scales.x) {
        this.chart.options.scales.x.grid.color = theme.gridColor
        this.chart.options.scales.x.ticks.color = theme.textColor
      }
      if (this.chart.options.scales.y) {
        this.chart.options.scales.y.grid.color = theme.gridColor
        this.chart.options.scales.y.ticks.color = theme.textColor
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

  getThemePalette(isDark) {
    return {
      textColor: isDark ? "#94a3b8" : "#64748b",
      gridColor: isDark ? "rgba(51, 65, 85, 0.4)" : "rgba(226, 232, 240, 0.8)",
      doughnutBorder: isDark ? "#0f172a" : "#ffffff",
      tooltipBg: isDark ? "rgba(15, 23, 42, 0.95)" : "rgba(30, 41, 59, 0.95)",
      tooltipTitle: "#ffffff",
      tooltipBody: isDark ? "#cbd5e1" : "#f1f5f9",
      tooltipBorder: isDark ? "rgba(51, 65, 85, 0.6)" : "rgba(203, 213, 225, 0.4)"
    }
  }

  buildConfig(isDark) {
    const theme = this.getThemePalette(isDark)
    const chartData = JSON.parse(JSON.stringify(this.dataValue))

    if (this.typeValue === "doughnut") {
      chartData.datasets.forEach((dataset) => {
        dataset.borderColor = theme.doughnutBorder
      })

      return {
        type: "doughnut",
        data: chartData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: "68%",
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
              cornerRadius: 8,
              callbacks: {
                label: (context) => {
                  const label = context.label || ""
                  const value = context.raw || 0
                  const total = context.dataset.data.reduce((a, b) => a + b, 0)
                  const percentage = total > 0 ? ((value / total) * 100).toFixed(1) : 0
                  return ` ${label}: ${this.formatCurrency(value)} (${percentage}%)`
                }
              }
            }
          },
          ...this.optionsValue
        }
      }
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
            cornerRadius: 8,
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
              font: { size: 10, weight: "500" },
              maxRotation: 0,
              autoSkip: true,
              maxTicksLimit: 15
            }
          },
          y: {
            grid: {
              color: theme.gridColor,
              drawBorder: false
            },
            ticks: {
              color: theme.textColor,
              font: { size: 10, weight: "500" },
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
