# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::PlanDiff do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

  describe "upgrade diff" do
    let(:user) { create(:user, plan: free_plan) }
    subject(:diff) { described_class.new(user: user, target_plan: enterprise_plan) }

    it "detects upgrade direction and positive price delta" do
      expect(diff.direction).to eq(:upgrade)
      expect(diff).to be_upgrade
      expect(diff).not_to be_downgrade
      expect(diff.price_delta_cents).to eq(7990)
    end

    it "returns gained features preserving Plan::AVAILABLE_FEATURES order and flags coming_soon" do
      expect(diff.gained_features).to eq(Plan::AVAILABLE_FEATURES)
      expect(diff.lost_features).to be_empty
      expect(diff.coming_soon?("export_reports")).to be true
      expect(diff.coming_soon?("custom_categories")).to be true
      expect(diff.coming_soon?("recurrences")).to be false

      coming_soon_items = diff.gained_feature_items.select(&:coming_soon?).map(&:key)
      expect(coming_soon_items).to eq(%w[export_reports custom_categories])
    end

    it "reports clears_custom_features? false when user has no override" do
      expect(diff.clears_custom_features?).to be false
      expect(diff.current_plan_off_grid?).to be false
    end
  end

  describe "downgrade diff with custom_features override" do
    let(:user) { create(:user, plan: enterprise_plan, custom_features: { "recurrences" => false }) }
    subject(:diff) { described_class.new(user: user, target_plan: pro_plan) }

    it "detects downgrade direction, lost features and custom_features clearing" do
      expect(diff.direction).to eq(:downgrade)
      expect(diff).to be_downgrade
      expect(diff.gained_features).to be_empty
      expect(diff.lost_features).to eq(%w[unlimited_transactions custom_categories])
      expect(diff.lost_feature_items.map { |i| [ i.key, i.coming_soon? ] }).to eq([
        [ "unlimited_transactions", false ],
        [ "custom_categories", true ]
      ])
      expect(diff.clears_custom_features?).to be true
    end
  end

  describe "same plan diff" do
    let(:user) { create(:user, plan: pro_plan, custom_features: { "export_reports" => false }) }
    subject(:diff) { described_class.new(user: user, target_plan: pro_plan) }

    it "detects same direction with no deltas and does not mark custom_features as cleared" do
      expect(diff.direction).to eq(:same)
      expect(diff).to be_same
      expect(diff.gained_features).to be_empty
      expect(diff.lost_features).to be_empty
      expect(diff.clears_custom_features?).to be false
    end
  end

  describe "lateral diff and off-grid current plan" do
    let!(:courtesy_plan) do
      create(
        :plan,
        :inactive,
        key: "courtesy_pro",
        name: "Courtesy Pro",
        price_cents: 2990,
        features: %w[recurrences custom_categories]
      )
    end
    let(:user) { create(:user, plan: courtesy_plan) }
    subject(:diff) { described_class.new(user: user, target_plan: pro_plan) }

    it "detects lateral direction, off-grid current plan, and bidirectional feature deltas" do
      expect(diff.direction).to eq(:lateral)
      expect(diff).to be_lateral
      expect(diff.current_plan_off_grid?).to be true
      expect(diff.gained_features).to eq(%w[advanced_charts export_reports])
      expect(diff.lost_features).to eq(%w[custom_categories])
    end
  end
end
