# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    name { "Ada Lovelace" }
    sequence(:username) { |n| "ada_lovelace_#{n}" }
    sequence(:email) { |n| "ada#{n}@sqrfinance.dev" }
    password { "SecretPass123!" }
    password_confirmation { password }
    admin { false }

    trait :admin do
      admin { true }
    end

    trait :with_pro_plan do
      association :plan, factory: %i[plan pro]
    end

    trait :with_enterprise_plan do
      association :plan, factory: %i[plan enterprise]
    end
  end
end
