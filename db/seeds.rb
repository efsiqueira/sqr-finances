# frozen_string_literal: true

plans = [
  {
    key: "free",
    name: "Free",
    price_cents: 0,
    description: "Plano essencial para controle financeiro diário",
    features: [],
    active: true,
    sort_order: 10,
    limits: {}
  },
  {
    key: "pro",
    name: "Pro",
    price_cents: 2990,
    description: "Recursos avançados para gestão financeira completa",
    features: %w[recurrences advanced_charts export_reports],
    active: true,
    sort_order: 20,
    limits: {}
  },
  {
    key: "enterprise",
    name: "Enterprise",
    price_cents: 7990,
    description: "Poder total com ferramentas analíticas e personalização",
    features: %w[recurrences advanced_charts export_reports unlimited_transactions custom_categories],
    active: true,
    sort_order: 30,
    limits: {}
  }
]

plans.each do |attributes|
  plan = Plan.find_or_initialize_by(key: attributes[:key])
  plan.update!(attributes)
end
