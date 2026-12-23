# frozen_string_literal: true

require "rails_helper"

RSpec.describe Subscription, type: :model do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }

  describe "constants" do
    it "defines lifecycle statuses" do
      expect(described_class::STATUSES).to eq(%w[active trialing pending_payment past_due canceled])
      expect(described_class::ACTIVE_STATUSES).to eq(%w[active trialing pending_payment past_due])
      expect(described_class::DEFAULT_PROVIDER).to eq("manual")
    end
  end

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:plan) }
    it { is_expected.to have_many(:plan_change_logs).dependent(:nullify) }
  end

  describe "validations" do
    subject(:subscription) { build(:subscription, user: create(:user, plan: free_plan), plan: free_plan, status: "canceled") }

    it { is_expected.to validate_inclusion_of(:status).in_array(described_class::STATUSES) }
    it { is_expected.to validate_length_of(:provider).is_at_most(50) }
    it { is_expected.to validate_length_of(:external_subscription_id).is_at_most(120) }

    it "assigns default status, provider and period start on create" do
      user = create(:user, plan: free_plan)
      user.subscriptions.delete_all

      sub = described_class.create!(user: user, plan: free_plan)
      expect(sub.status).to eq("active")
      expect(sub.provider).to eq("manual")
      expect(sub.current_period_starts_at).to be_present
    end

    it "prevents more than one active-lifecycle subscription per user at model and database level" do
      user = create(:user, plan: free_plan)

      duplicate = build(:subscription, user: user, plan: pro_plan, status: "trialing")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:user_id]).to be_present

      expect do
        duplicate.save!(validate: false)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows canceled historical subscriptions alongside an active subscription" do
      user = create(:user, plan: free_plan)

      canceled_first = create(:subscription, :canceled, user: user, plan: pro_plan)
      canceled_second = create(:subscription, :canceled, user: user, plan: free_plan)

      expect(canceled_first).to be_persisted
      expect(canceled_second).to be_persisted
      expect(user.subscriptions.count).to eq(3)
    end

    it "enforces valid status check constraint in PostgreSQL" do
      user = create(:user, plan: free_plan)
      invalid_sub = build(:subscription, user: user, plan: free_plan, status: "invalid_status")

      expect do
        invalid_sub.save!(validate: false)
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "predicates" do
    it "identifies active, canceled and active_lifecycle statuses" do
      active_sub = build(:subscription, status: "active")
      past_due_sub = build(:subscription, status: "past_due")
      canceled_sub = build(:subscription, status: "canceled")

      expect(active_sub.active?).to be true
      expect(active_sub.active_lifecycle?).to be true
      expect(active_sub.canceled?).to be false

      expect(past_due_sub.active?).to be false
      expect(past_due_sub.active_lifecycle?).to be true

      expect(canceled_sub.canceled?).to be true
      expect(canceled_sub.active_lifecycle?).to be false
    end
  end
end
