# frozen_string_literal: true

require "rails_helper"

RSpec.describe Current, type: :model do
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let(:user) { create(:user, plan: pro_plan) }

  after do
    described_class.reset
  end

  describe "plan and feature helpers" do
    it "delegates plan and feature verification when user is set" do
      described_class.user = user

      expect(described_class.user.plan).to eq(pro_plan)
      expect(described_class.user.can_use_feature?(:recurrences)).to be true
      expect(described_class.user.can_use_feature?(:unlimited_transactions)).to be false

      # Class-level delegation
      expect(described_class.plan).to eq(pro_plan)
      expect(described_class.can_use_feature?(:recurrences)).to be true
      expect(described_class.can_use_feature?(:unlimited_transactions)).to be false
    end

    it "handles nil user gracefully" do
      described_class.user = nil

      expect(described_class.plan).to be_nil
      expect(described_class.can_use_feature?(:recurrences)).to be false
    end
  end
end
