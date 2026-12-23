# frozen_string_literal: true

module Billing
  module Gateways
    class ManualGateway < Billing::Gateway
      PROVIDER_NAME = "manual"

      def change_plan(subscription:, target_plan:, actor:, idempotency_key: nil)
        Response.new(
          status: "active",
          provider: PROVIDER_NAME,
          external_subscription_id: subscription.external_subscription_id,
          checkout_url: nil,
          current_period_starts_at: Time.current,
          current_period_ends_at: nil
        )
      end

      def cancel_subscription(subscription:, at_period_end: true)
        Response.new(
          status: "canceled",
          provider: PROVIDER_NAME,
          external_subscription_id: subscription.external_subscription_id,
          checkout_url: nil,
          current_period_starts_at: subscription.current_period_starts_at,
          current_period_ends_at: nil
        )
      end

      def sync_subscription(external_id:)
        Response.new(
          status: "active",
          provider: PROVIDER_NAME,
          external_subscription_id: external_id,
          checkout_url: nil,
          current_period_starts_at: nil,
          current_period_ends_at: nil
        )
      end

      def verify_and_parse_webhook(request:)
        raise NotImplementedError, "ManualGateway does not support webhooks"
      end
    end
  end
end
