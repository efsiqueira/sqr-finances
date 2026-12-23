# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

  describe "#plan_badge" do
    it "renders semantic neutral token badge for free plan" do
      badge = helper.plan_badge(free_plan)
      expect(badge).to include("bg-surface-subtle", "text-fg-secondary", "border-border-default", "bg-fg-muted")
      expect(badge).to include('aria-hidden="true"')
      expect(badge).to include("Gratuito")
      expect(badge).not_to include("bg-slate-100", "purple", "bg-gradient")
    end

    it "renders semantic brand token badge for pro plan" do
      badge = helper.plan_badge(pro_plan)
      expect(badge).to include("bg-brand-soft-bg", "text-brand-soft-fg", "border-brand-primary/25", "bg-brand-primary")
      expect(badge).to include("Pro")
      expect(badge).not_to include("bg-blue-100", "purple", "bg-gradient")
    end

    it "renders semantic warning token badge for enterprise plan" do
      badge = helper.plan_badge(enterprise_plan)
      expect(badge).to include("bg-warning-bg", "text-warning-fg", "border-warning-fg/25", "bg-warning-fg")
      expect(badge).to include("Enterprise")
      expect(badge).not_to include("bg-amber-100", "purple", "bg-gradient")
    end

    it "supports xs size variant" do
      badge = helper.plan_badge(pro_plan, size: :xs)
      expect(badge).to include("px-2 py-0.5 text-xs")
    end

    it "returns nil when plan is nil" do
      expect(helper.plan_badge(nil)).to be_nil
    end
  end

  describe "#can_use_feature?" do
    let(:user) { create(:user, plan: pro_plan) }

    after { Current.reset }

    it "returns feature permission for Current.user" do
      Current.user = user
      expect(helper.can_use_feature?(:recurrences)).to be true
      expect(helper.can_use_feature?(:unlimited_transactions)).to be false
    end

    it "returns false when Current.user is nil" do
      Current.user = nil
      expect(helper.can_use_feature?(:recurrences)).to be false
    end
  end
end
