# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlansHelper, type: :helper do
  let(:free_plan) { build_stubbed(:plan, key: "free", name: "Free", price_cents: 0, features: []) }
  let(:pro_plan) { build_stubbed(:plan, key: "pro", name: "Pro", price_cents: 2990, features: %w[recurrences advanced_charts export_reports]) }
  let(:enterprise_plan) { build_stubbed(:plan, key: "enterprise", name: "Enterprise", price_cents: 7990, features: Plan::AVAILABLE_FEATURES) }

  describe "#plan_formatted_price" do
    it "returns free label for zero price_cents" do
      expect(helper.plan_formatted_price(free_plan)).to eq(I18n.t("plans.price.free_label"))
    end

    it "formats positive prices as currency" do
      expect(helper.plan_formatted_price(pro_plan)).to include("29,90")
    end
  end

  describe "#plan_unique_features" do
    let(:all_plans) { [ free_plan, pro_plan, enterprise_plan ] }

    it "returns base features for the first plan" do
      expect(helper.plan_unique_features(free_plan, all_plans)).to eq(Plan::BASE_FEATURES)
    end

    it "returns incremental features for higher plans" do
      expect(helper.plan_unique_features(pro_plan, all_plans)).to eq(%w[recurrences advanced_charts export_reports])
      expect(helper.plan_unique_features(enterprise_plan, all_plans)).to eq(%w[unlimited_transactions custom_categories])
    end
  end

  describe "#plan_card_cta_label" do
    it "returns current label for active plan" do
      expect(helper.plan_card_cta_label(pro_plan, pro_plan)).to eq(I18n.t("plans.cards.current_button"))
    end

    it "returns upgrade label when target price is higher" do
      expect(helper.plan_card_cta_label(enterprise_plan, pro_plan)).to include("Enterprise")
    end

    it "returns change label when target price is lower" do
      expect(helper.plan_card_cta_label(free_plan, pro_plan)).to include("Gratuito")
    end
  end
end
