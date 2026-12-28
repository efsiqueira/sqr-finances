// Camadas abertas, da mais alta para a mais baixa (TS-005 §2). Lê o DOM para
// não exigir um gerenciador de estado nem mudar os controllers existentes.
const LAYERS = [
  ["dialog", "dialog[open]"],
  ["calendar", ".flatpickr-calendar.open"],
  ["menu", '[data-dropdown-target="menu"], [data-inline-badge-target="menu"], [data-custom-select-target="menu"]'],
  ["title", '[data-inline-edit-target="form"]'],
  ["panel", '[data-controller~="drawer"][aria-hidden="false"], turbo-frame#modal > *'],
  ["search", "input[name=query]:focus"]
]

export function isVisible(element) {
  return element.getClientRects().length > 0 && getComputedStyle(element).visibility !== "hidden"
}

export function openLayer() {
  const layer = LAYERS.find(([, selector]) => Array.from(document.querySelectorAll(selector)).some(isVisible))
  return layer ? layer[0] : null
}
