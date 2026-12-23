# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Result do
  describe "factory builders and predicates" do
    it "builds an ok result" do
      result = described_class.ok(subscription: :sub, plan_change_log: :log, checkout_url: nil)

      expect(result).to be_ok
      expect(result).not_to be_noop
      expect(result).not_to be_conflict
      expect(result).not_to be_invalid
      expect(result.subscription).to eq(:sub)
      expect(result.plan_change_log).to eq(:log)
      expect(result.error_code).to be_nil
      expect(result.checkout_url).to be_nil
    end

    it "builds a noop result" do
      result = described_class.noop(subscription: :sub)

      expect(result).to be_noop
      expect(result).not_to be_ok
      expect(result.subscription).to eq(:sub)
      expect(result.plan_change_log).to be_nil
    end

    it "builds a conflict result" do
      result = described_class.conflict(error_code: :plan_changed_concurrently, error_message: "Changed")

      expect(result).to be_conflict
      expect(result.error_code).to eq(:plan_changed_concurrently)
      expect(result.error_message).to eq("Changed")
    end

    it "builds an invalid result" do
      result = described_class.invalid(error_code: :reason_required, error_message: "Required")

      expect(result).to be_invalid
      expect(result.error_code).to eq(:reason_required)
      expect(result.error_message).to eq("Required")
    end
  end
end
