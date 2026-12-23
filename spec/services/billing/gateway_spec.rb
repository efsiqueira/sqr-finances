# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Gateway do
  describe ".for" do
    it "defaults to ManualGateway when provider and env are omitted" do
      allow(ENV).to receive(:fetch).with("BILLING_PROVIDER", "manual").and_return("manual")

      expect(described_class.for).to be_a(Billing::Gateways::ManualGateway)
    end

    it "resolves explicit manual provider case-insensitively" do
      expect(described_class.for(" MANUAL ")).to be_a(Billing::Gateways::ManualGateway)
    end

    it "raises UnknownProviderError for unregistered providers" do
      expect { described_class.for("unknown_gateway") }.to raise_error(
        Billing::Gateway::UnknownProviderError,
        /unknown_gateway/
      )
    end
  end

  describe "abstract port interface" do
    subject(:gateway) { described_class.new }

    it "raises NotImplementedError on base methods" do
      expect { gateway.change_plan(subscription: nil, target_plan: nil, actor: nil) }.to raise_error(NotImplementedError)
      expect { gateway.cancel_subscription(subscription: nil) }.to raise_error(NotImplementedError)
      expect { gateway.sync_subscription(external_id: "ext_1") }.to raise_error(NotImplementedError)
      expect { gateway.verify_and_parse_webhook(request: nil) }.to raise_error(NotImplementedError)
    end
  end

  describe Billing::Gateways::ManualGateway do
    subject(:gateway) { described_class.new }

    let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
    let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
    let(:user) { create(:user, plan: free_plan) }
    let(:subscription) { user.active_subscription }

    describe "#change_plan" do
      it "returns immediate active response with manual provider and no checkout_url" do
        response = gateway.change_plan(subscription: subscription, target_plan: pro_plan, actor: user)

        expect(response.status).to eq("active")
        expect(response.provider).to eq("manual")
        expect(response.checkout_url).to be_nil
        expect(response.current_period_starts_at).to be_present
      end
    end

    describe "#cancel_subscription" do
      it "returns canceled manual response" do
        response = gateway.cancel_subscription(subscription: subscription)

        expect(response.status).to eq("canceled")
        expect(response.provider).to eq("manual")
      end
    end

    describe "#sync_subscription" do
      it "returns active manual no-op response" do
        response = gateway.sync_subscription(external_id: "manual_1")

        expect(response.status).to eq("active")
        expect(response.provider).to eq("manual")
        expect(response.external_subscription_id).to eq("manual_1")
      end
    end

    describe "#verify_and_parse_webhook" do
      it "raises NotImplementedError" do
        expect { gateway.verify_and_parse_webhook(request: double("request")) }.to raise_error(NotImplementedError)
      end
    end
  end
end
