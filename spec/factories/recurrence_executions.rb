# frozen_string_literal: true

FactoryBot.define do
  factory :recurrence_execution do
    association :recurrence
    financial_transaction { association :transaction, user: recurrence.user }
    scheduled_for { Date.current }

    trait :without_transaction do
      financial_transaction { nil }
    end
  end
end
