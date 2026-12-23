# frozen_string_literal: true

module Billing
  class Gateway
    class UnknownProviderError < ArgumentError; end

    Response = Data.define(
      :status,
      :provider,
      :external_subscription_id,
      :checkout_url,
      :current_period_starts_at,
      :current_period_ends_at
    )

    def self.providers
      {
        "manual" => Billing::Gateways::ManualGateway
      }
    end

    def self.for(provider = nil)
      resolved = provider.presence || ENV.fetch("BILLING_PROVIDER", "manual").presence || "manual"
      key = resolved.to_s.strip.downcase
      gateway_class = providers[key]
      raise UnknownProviderError, "Unknown billing provider: #{key}" unless gateway_class

      gateway_class.new
    end

    def change_plan(subscription:, target_plan:, actor:, idempotency_key: nil)
      raise NotImplementedError, "#{self.class.name}#change_plan must be implemented"
    end

    def cancel_subscription(subscription:, at_period_end: true)
      raise NotImplementedError, "#{self.class.name}#cancel_subscription must be implemented"
    end

    def sync_subscription(external_id:)
      raise NotImplementedError, "#{self.class.name}#sync_subscription must be implemented"
    end

    def verify_and_parse_webhook(request:)
      raise NotImplementedError, "#{self.class.name}#verify_and_parse_webhook must be implemented"
    end
  end
end
