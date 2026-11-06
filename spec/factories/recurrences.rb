# frozen_string_literal: true

FactoryBot.define do
  factory :recurrence do
    association :user
    title { "Aluguel" }
    amount { BigDecimal("2200.00") }
    transaction_type { "expense" }
    payment_method { "pix" }
    frequency { "monthly" }
    start_date { Date.current.beginning_of_month }
    end_date { nil }
    active { true }
    deleted_at { nil }

    trait :income do
      title { "Salário Recorrente" }
      transaction_type { "income" }
      payment_method { nil }
    end

    trait :expense do
      title { "Aluguel" }
      transaction_type { "expense" }
      payment_method { "pix" }
    end
  end
end
