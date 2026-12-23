# frozen_string_literal: true

FactoryBot.define do
  factory :plan_change_log do
    association :user
    subscription { user.active_subscription }
    from_plan { Plan.find_by(key: "free") || create(:plan, :free) }
    to_plan { Plan.find_by(key: "pro") || create(:plan, :pro) }
    changed_by { user }
    source { "self_service" }
    reason { nil }
    custom_features_cleared { false }
    previous_price_cents { from_plan.price_cents }
    new_price_cents { to_plan.price_cents }
    metadata { { "provider" => "manual" } }

    trait :admin do
      source { "admin" }
      reason { "Ajuste solicitado via suporte." }
    end
  end
end
