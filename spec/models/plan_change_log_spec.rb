# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanChangeLog, type: :model do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:subscription).optional }
    it { is_expected.to belong_to(:from_plan).class_name("Plan") }
    it { is_expected.to belong_to(:to_plan).class_name("Plan") }
    it { is_expected.to belong_to(:changed_by).class_name("User").optional }
  end

  describe "validations" do
    subject(:log) { build(:plan_change_log, from_plan: free_plan, to_plan: pro_plan) }

    it { is_expected.to validate_presence_of(:source) }
    it { is_expected.to validate_inclusion_of(:source).in_array(described_class::SOURCES) }
    it { is_expected.to validate_numericality_of(:previous_price_cents).only_integer.is_greater_than_or_equal_to(0) }
    it { is_expected.to validate_numericality_of(:new_price_cents).only_integer.is_greater_than_or_equal_to(0) }

    it "requires reason when source is admin" do
      admin_log = build(:plan_change_log, :admin, reason: "   ", from_plan: free_plan, to_plan: pro_plan)
      expect(admin_log).not_to be_valid
      expect(admin_log.errors[:reason]).to be_present
    end

    it "allows blank reason when source is self_service" do
      self_log = build(:plan_change_log, source: "self_service", reason: nil, from_plan: free_plan, to_plan: pro_plan)
      expect(self_log).to be_valid
    end

    it "rejects reason longer than 500 characters" do
      long_log = build(:plan_change_log, :admin, reason: "a" * 501, from_plan: free_plan, to_plan: pro_plan)
      expect(long_log).not_to be_valid
      expect(long_log.errors[:reason]).to be_present
    end

    it "validates metadata is a hash" do
      log.metadata = "not-a-hash"
      expect(log).not_to be_valid
      expect(log.errors[:metadata]).to be_present
    end

    it "enforces source check constraint at PostgreSQL level" do
      invalid_log = build(:plan_change_log, source: "unknown", from_plan: free_plan, to_plan: pro_plan)
      expect { invalid_log.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "immutability (append-only)" do
    let!(:log) { create(:plan_change_log, from_plan: free_plan, to_plan: pro_plan) }

    it "marks persisted records as readonly" do
      expect(log).to be_readonly
      expect(build(:plan_change_log, from_plan: free_plan, to_plan: pro_plan)).not_to be_readonly
    end

    it "raises ActiveRecord::ReadOnlyRecord on update" do
      expect { log.update!(reason: "Tentativa de alteração") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end

    it "raises ActiveRecord::ReadOnlyRecord on destroy" do
      expect { log.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end
  end

  describe ".recent_first" do
    it "orders logs from newest to oldest" do
      user = create(:user, plan: free_plan)
      older = create(:plan_change_log, user: user, from_plan: free_plan, to_plan: pro_plan, created_at: 2.days.ago)
      newer = create(:plan_change_log, user: user, from_plan: pro_plan, to_plan: free_plan, created_at: 1.hour.ago)

      expect(user.plan_change_logs.recent_first.to_a).to eq([ newer, older ])
    end
  end
end
