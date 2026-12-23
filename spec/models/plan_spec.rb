# frozen_string_literal: true

require "rails_helper"

RSpec.describe Plan, type: :model do
  subject(:plan) { build(:plan, :pro) }

  describe "constants" do
    it "defines AVAILABLE_FEATURES" do
      expect(described_class::AVAILABLE_FEATURES).to match_array(
        %w[recurrences advanced_charts export_reports unlimited_transactions custom_categories]
      )
    end
  end

  describe "associations" do
    it "defines has_many users with dependent restrict_with_error" do
      association = described_class.reflect_on_association(:users)
      expect(association.macro).to eq(:has_many)
      expect(association.options[:dependent]).to eq(:restrict_with_error)
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(100) }
    it { is_expected.to validate_presence_of(:key) }
    it { is_expected.to validate_length_of(:key).is_at_most(50) }
    it { is_expected.to validate_numericality_of(:price_cents).is_greater_than_or_equal_to(0) }

    it "validates uniqueness of key case-insensitively" do
      create(:plan, key: "unique_plan")
      duplicate = build(:plan, key: "UNIQUE_PLAN")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:key]).to be_present
    end

    it "validates features format must be an array" do
      plan.features = "invalid"
      expect(plan).not_to be_valid
      expect(plan.errors[:features]).to be_present
    end

    it "validates features only contain known available features" do
      plan.features = %w[recurrences unknown_feature]
      expect(plan).not_to be_valid
      expect(plan.errors[:features]).to include("contém funcionalidades desconhecidas: unknown_feature")
    end
  end

  describe "normalizations" do
    it "normalizes key to lowercase and strips whitespace" do
      plan = create(:plan, key: "  CUSTOM_key  ")
      expect(plan.key).to eq("custom_key")
    end
  end

  describe "class methods" do
    describe ".default_plan" do
      it "returns the free plan if present" do
        free_plan = described_class.find_by(key: "free") || create(:plan, :free)
        expect(described_class.default_plan).to eq(free_plan)
      end

      it "creates the free plan if no plans exist" do
        described_class.delete_all
        default = described_class.default_plan
        expect(default).to be_present
        expect(default.key).to eq("free")
        expect(default.name).to eq("Free")
      end
    end

    describe ".free, .pro, .enterprise" do
      it "finds plans by their canonical keys" do
        free = described_class.find_by(key: "free") || create(:plan, :free)
        pro = described_class.find_by(key: "pro") || create(:plan, :pro)
        enterprise = described_class.find_by(key: "enterprise") || create(:plan, :enterprise)

        expect(described_class.free).to eq(free)
        expect(described_class.pro).to eq(pro)
        expect(described_class.enterprise).to eq(enterprise)
      end
    end
  end

  describe "instance methods" do
    let(:free_plan) { described_class.find_by(key: "free") || create(:plan, :free) }
    let(:pro_plan) { described_class.find_by(key: "pro") || create(:plan, :pro) }
    let(:enterprise_plan) { described_class.find_by(key: "enterprise") || create(:plan, :enterprise) }

    describe "#free?, #pro?, #enterprise?" do
      it "identifies free plan correctly" do
        expect(free_plan.free?).to be true
        expect(free_plan.pro?).to be false
        expect(free_plan.enterprise?).to be false
      end

      it "identifies pro plan correctly" do
        expect(pro_plan.free?).to be false
        expect(pro_plan.pro?).to be true
        expect(pro_plan.enterprise?).to be false
      end

      it "identifies enterprise plan correctly" do
        expect(enterprise_plan.free?).to be false
        expect(enterprise_plan.pro?).to be false
        expect(enterprise_plan.enterprise?).to be true
      end
    end

    describe "#has_feature?" do
      it "returns true when feature is present in plan" do
        expect(pro_plan.has_feature?(:recurrences)).to be true
        expect(pro_plan.has_feature?("recurrences")).to be true
      end

      it "returns false when feature is not present in plan" do
        expect(free_plan.has_feature?(:recurrences)).to be false
        expect(pro_plan.has_feature?(:unlimited_transactions)).to be false
      end

      it "returns false for blank feature" do
        expect(pro_plan.has_feature?("")).to be false
        expect(pro_plan.has_feature?(nil)).to be false
      end
    end

    describe "#price" do
      it "converts price_cents to decimal currency" do
        expect(free_plan.price).to eq(0.0)
        expect(pro_plan.price).to eq(29.90)
        expect(enterprise_plan.price).to eq(79.90)
      end
    end
  end

describe "billing catalog attributes, scopes and helpers" do
  let!(:free_plan) { described_class.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { described_class.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { described_class.find_by(key: "enterprise") || create(:plan, :enterprise) }
  let!(:inactive_plan) { create(:plan, :inactive, key: "legacy_vip", name: "Legacy VIP", sort_order: 5) }

  it "defines BASE_FEATURES, COMING_SOON_FEATURES and total feature count of 6" do
    expect(described_class::BASE_FEATURES).to eq(%w[transactions_and_dashboard])
    expect(described_class::COMING_SOON_FEATURES).to eq(%w[export_reports custom_categories])
    expect(described_class.total_features_count).to eq(6)
    expect(described_class.coming_soon_feature?(:export_reports)).to be true
    expect(described_class.coming_soon_feature?(:recurrences)).to be false
  end

  it "validates limits format and sort_order integer" do
    plan = build(:plan, limits: "invalid")
    expect(plan).not_to be_valid
    expect(plan.errors[:limits]).to be_present

    plan_bad_order = build(:plan, sort_order: 1.5)
    expect(plan_bad_order).not_to be_valid
    expect(plan_bad_order.errors[:sort_order]).to be_present
  end

  it "filters active plans and orders deterministically by sort_order" do
    free_plan.update!(sort_order: 10)
    pro_plan.update!(sort_order: 20)
    enterprise_plan.update!(sort_order: 30)

    expect(described_class.active.ordered.pluck(:key)).to eq(%w[free pro enterprise])
    expect(described_class.active).not_to include(inactive_plan)
  end

  it "computes included_features_count matching 1/6, 4/6 and 6/6" do
    expect(free_plan.included_features_count).to eq(1)
    expect(pro_plan.included_features_count).to eq(4)
    expect(enterprise_plan.included_features_count).to eq(6)
  end

  it "returns ordered_features in Plan::AVAILABLE_FEATURES order" do
    custom = build(:plan, features: %w[export_reports recurrences])
    expect(custom.ordered_features).to eq(%w[recurrences export_reports])
  end

  it "declares subscriptions and plan_change_logs associations with restrict_with_error" do
    expect(described_class.reflect_on_association(:subscriptions).options[:dependent]).to eq(:restrict_with_error)
    expect(described_class.reflect_on_association(:outgoing_plan_change_logs).options[:dependent]).to eq(:restrict_with_error)
    expect(described_class.reflect_on_association(:incoming_plan_change_logs).options[:dependent]).to eq(:restrict_with_error)
  end
end
end
