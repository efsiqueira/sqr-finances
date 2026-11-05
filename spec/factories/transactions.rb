# frozen_string_literal: true

FactoryBot.define do
  factory :transaction do
    association :user
    title { "Salário Mensal" }
    amount { BigDecimal("5000.00") }
    transaction_type { "income" }
    payment_method { nil }
    occurred_at { Time.current }

    trait :income do
      transaction_type { "income" }
      payment_method { nil }
    end

    trait :expense do
      title { "Supermercado" }
      amount { BigDecimal("350.50") }
      transaction_type { "expense" }
      payment_method { "pix" }
    end
  end
end
