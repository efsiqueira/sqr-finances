# frozen_string_literal: true

FactoryBot.define do
  factory :plan do
    name { "Pro" }
    sequence(:key) { |n| "pro_#{n}" }
    price_cents { 2990 }
    description { "Recursos avançados para gestão financeira completa" }
    features { %w[recurrences advanced_charts export_reports] }
    active { true }
    sort_order { 20 }
    limits { {} }

    trait :free do
      name { "Free" }
      key { "free" }
      price_cents { 0 }
      description { "Plano essencial para controle financeiro diário" }
      features { [] }
      active { true }
      sort_order { 10 }
      limits { {} }
    end

    trait :pro do
      name { "Pro" }
      key { "pro" }
      price_cents { 2990 }
      description { "Recursos avançados para gestão financeira completa" }
      features { %w[recurrences advanced_charts export_reports] }
      active { true }
      sort_order { 20 }
      limits { {} }
    end

    trait :enterprise do
      name { "Enterprise" }
      key { "enterprise" }
      price_cents { 7990 }
      description { "Poder total com ferramentas analíticas e personalização" }
      features { %w[recurrences advanced_charts export_reports unlimited_transactions custom_categories] }
      active { true }
      sort_order { 30 }
      limits { {} }
    end

    trait :inactive do
      active { false }
      sort_order { 99 }
    end
  end
end
