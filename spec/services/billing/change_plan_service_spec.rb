# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::ChangePlanService do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

  let(:user) { create(:user, plan: free_plan) }
  let(:admin) { create(:user, :admin, plan: free_plan) }

  before do
    allow(TelemetryService).to receive(:capture)
  end

  describe "self_service plan change" do
    it "upgrades the user plan atomically, updates subscription, logs immutably and captures telemetry" do
      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: user,
        source: "self_service",
        expected_from_plan_id: free_plan.id
      )

      expect(result).to be_ok
      expect(result.checkout_url).to be_nil
      expect(user.reload.plan).to eq(pro_plan)
      expect(user.active_subscription.plan).to eq(pro_plan)
      expect(user.active_subscription.status).to eq("active")
      expect(user.active_subscription.provider).to eq("manual")

      log = result.plan_change_log
      expect(log).to be_persisted
      expect(log.user).to eq(user)
      expect(log.subscription).to eq(user.active_subscription)
      expect(log.from_plan).to eq(free_plan)
      expect(log.to_plan).to eq(pro_plan)
      expect(log.changed_by).to eq(user)
      expect(log.source).to eq("self_service")
      expect(log.reason).to be_nil
      expect(log.custom_features_cleared).to be false
      expect(log.previous_price_cents).to eq(0)
      expect(log.new_price_cents).to eq(2990)
      expect(log.metadata).to eq({ "provider" => "manual" })

      expect(TelemetryService).to have_received(:capture).with(
        "plan_changed",
        {
          from_plan: "free",
          to_plan: "pro",
          source: "self_service",
          custom_features_cleared: false
        },
        user: user
      )
    end

    it "clears custom_features atomically and stores snapshot in log metadata" do
      user.update!(custom_features: { "recurrences" => true, "export_reports" => true })

      result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_ok
      expect(user.reload.custom_features).to eq({})
      expect(user.custom_features_override?).to be false
      expect(result.plan_change_log.custom_features_cleared).to be true
      expect(result.plan_change_log.metadata["previous_custom_features"]).to eq(
        { "recurrences" => true, "export_reports" => true }
      )
      expect(TelemetryService).to have_received(:capture).with(
        "plan_changed",
        hash_including(custom_features_cleared: true),
        user: user
      )
    end

    it "allows switching away from an inactive off-grid plan to an active plan" do
      off_grid = create(:plan, :inactive, key: "legacy_vip", name: "Legacy VIP", price_cents: 5000)
      user.update!(plan: off_grid)
      user.active_subscription.update!(plan: off_grid)

      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_ok
      expect(user.reload.plan).to eq(pro_plan)
      expect(result.plan_change_log.from_plan).to eq(off_grid)
    end

    it "rejects another user acting on behalf of the target user" do
      other_user = create(:user, plan: free_plan)

      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: other_user,
        source: "self_service"
      )

      expect(result).to be_invalid
      expect(result.error_code).to eq(:unauthorized_actor)
      expect(user.reload.plan).to eq(free_plan)
      expect(PlanChangeLog.count).to eq(0)
      expect(TelemetryService).not_to have_received(:capture)
    end

    it "rejects switching to an inactive plan in self_service" do
      inactive_plan = create(:plan, :inactive, key: "hidden_courtesy", name: "Courtesy")

      result = described_class.call(
        user: user,
        target_plan: inactive_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_invalid
      expect(result.error_code).to eq(:inactive_target_plan)
      expect(user.reload.plan).to eq(free_plan)
      expect(PlanChangeLog.count).to eq(0)
    end
  end

  describe "admin plan change" do
    it "changes plan with mandatory reason and never sends reason to TelemetryService" do
      result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: admin,
        source: "admin",
        reason: "  Cortesia comercial aprovada pelo suporte  "
      )

      expect(result).to be_ok
      expect(user.reload.plan).to eq(enterprise_plan)
      expect(result.plan_change_log.source).to eq("admin")
      expect(result.plan_change_log.changed_by).to eq(admin)
      expect(result.plan_change_log.reason).to eq("Cortesia comercial aprovada pelo suporte")

      expect(TelemetryService).to have_received(:capture).with(
        "plan_changed",
        {
          from_plan: "free",
          to_plan: "enterprise",
          source: "admin",
          custom_features_cleared: false
        },
        user: user
      )
    end

    it "allows admin to change their own plan recording admin source" do
      result = described_class.call(
        user: admin,
        target_plan: pro_plan,
        actor: admin,
        source: "admin",
        reason: "Teste interno de conta administrativa"
      )

      expect(result).to be_ok
      expect(admin.reload.plan).to eq(pro_plan)
      expect(result.plan_change_log.source).to eq("admin")
      expect(result.plan_change_log.changed_by).to eq(admin)
    end

    it "allows admin to assign an inactive/courtesy plan" do
      courtesy = create(:plan, :inactive, key: "courtesy", name: "Courtesy")

      result = described_class.call(
        user: user,
        target_plan: courtesy,
        actor: admin,
        source: "admin",
        reason: "Plano de cortesia"
      )

      expect(result).to be_ok
      expect(user.reload.plan).to eq(courtesy)
    end

    it "rejects blank reason for admin changes without mutating database" do
      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: admin,
        source: "admin",
        reason: "   "
      )

      expect(result).to be_invalid
      expect(result.error_code).to eq(:reason_required)
      expect(user.reload.plan).to eq(free_plan)
      expect(PlanChangeLog.count).to eq(0)
    end

    it "rejects reason longer than 500 characters" do
      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: admin,
        source: "admin",
        reason: "x" * 501
      )

      expect(result).to be_invalid
      expect(result.error_code).to eq(:reason_too_long)
      expect(user.reload.plan).to eq(free_plan)
    end

    it "rejects non-admin actor when source is admin" do
      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: user,
        source: "admin",
        reason: "Tentativa indevida"
      )

      expect(result).to be_invalid
      expect(result.error_code).to eq(:unauthorized_actor)
      expect(user.reload.plan).to eq(free_plan)
    end
  end

  describe "no-op, concurrency conflict, backfill and atomicity" do
    it "returns noop without logging or clearing custom_features when target equals current plan" do
      user.update!(custom_features: { "recurrences" => true })

      result = described_class.call(
        user: user,
        target_plan: free_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_noop
      expect(result.subscription).to eq(user.active_subscription)
      expect(result.plan_change_log).to be_nil
      expect(user.reload.custom_features).to eq({ "recurrences" => true })
      expect(PlanChangeLog.count).to eq(0)
      expect(TelemetryService).not_to have_received(:capture)
    end

    it "returns conflict without mutating when expected_from_plan_id diverges" do
      # Simula alteração concorrente pelo admin enquanto usuário revisava
      described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: admin,
        source: "admin",
        reason: "Upgrade concorrente"
      )

      result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: user,
        source: "self_service",
        expected_from_plan_id: free_plan.id
      )

      expect(result).to be_conflict
      expect(result.error_code).to eq(:plan_changed_concurrently)
      expect(user.reload.plan).to eq(pro_plan)
      expect(PlanChangeLog.count).to eq(1)
    end

    it "does not create a subscription on conflict for a legacy user without active subscription" do
      user.subscriptions.delete_all

      result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: user,
        source: "self_service",
        expected_from_plan_id: pro_plan.id
      )

      expect(result).to be_conflict
      expect(user.subscriptions.count).to eq(0)
    end

    it "creates an active manual subscription if a legacy user has none before applying change" do
      user.subscriptions.delete_all

      result = described_class.call(
        user: user,
        target_plan: pro_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_ok
      expect(user.subscriptions.count).to eq(1)
      expect(user.active_subscription.plan).to eq(pro_plan)
      expect(user.active_subscription.provider).to eq("manual")
    end

    it "rolls back all changes and skips telemetry if log persistence fails" do
      user.update!(custom_features: { "recurrences" => true })
      allow(PlanChangeLog).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "db failure")

      expect do
        described_class.call(
          user: user,
          target_plan: pro_plan,
          actor: user,
          source: "self_service"
        )
      end.to raise_error(ActiveRecord::StatementInvalid)

      user.reload
      expect(user.plan).to eq(free_plan)
      expect(user.custom_features).to eq({ "recurrences" => true })
      expect(user.active_subscription.reload.plan).to eq(free_plan)
      expect(TelemetryService).not_to have_received(:capture)
    end

    it "reconciles a divergent active subscription before returning noop (PEND-01)" do
      user.update_column(:plan_id, enterprise_plan.id)
      expect(user.active_subscription.reload.plan_id).to eq(free_plan.id)

      result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_noop
      expect(result.subscription.reload.plan).to eq(enterprise_plan)
      expect(user.active_subscription.reload.plan).to eq(enterprise_plan)
      expect(user.plan_change_logs.count).to eq(1)

      log = user.plan_change_logs.first
      expect(log.source).to eq("system")
      expect(log.changed_by).to be_nil
      expect(log.from_plan).to eq(free_plan)
      expect(log.to_plan).to eq(enterprise_plan)
      expect(log.reason).to eq(Billing::ChangePlanService::RECONCILIATION_REASON)
      expect(log.metadata).to include("reconciled" => true, "reference" => "PEND-01", "provider" => "manual")

      # Segunda chamada idempotente não gera log extra
      second_result = described_class.call(
        user: user,
        target_plan: enterprise_plan,
        actor: user,
        source: "self_service"
      )
      expect(second_result).to be_noop
      expect(user.plan_change_logs.count).to eq(1)
    end

    it "creates and reconciles a missing active subscription before returning noop (PEND-01)" do
      user.subscriptions.delete_all

      result = described_class.call(
        user: user,
        target_plan: free_plan,
        actor: user,
        source: "self_service"
      )

      expect(result).to be_noop
      expect(result.subscription).to be_persisted
      expect(result.subscription.plan).to eq(free_plan)
      expect(user.plan_change_logs.count).to eq(1)
      expect(user.plan_change_logs.first.source).to eq("system")
      expect(user.plan_change_logs.first.metadata).to include("reconciled" => true, "reference" => "PEND-01", "missing_subscription" => true)
    end
  end
end
