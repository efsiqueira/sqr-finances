# frozen_string_literal: true

FactoryBot.define do
  factory :subscription do
    association :user
    plan { user.plan }
    status { "active" }
    provider { "manual" }
    current_period_starts_at { Time.current }

    trait :canceled do
      status { "canceled" }
      canceled_at { Time.current }
    end
  end
end
