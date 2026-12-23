# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261223182000_reconcile_divergent_user_subscriptions")

RSpec.describe ReconcileDivergentUserSubscriptions do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

  it "reconciles divergent active subscriptions to users.plan_id idempotently with system audit logs" do
    divergent_user = create(:user, plan: free_plan)
    divergent_user.update_column(:plan_id, enterprise_plan.id)

    consistent_user = create(:user, plan: pro_plan)

    expect(divergent_user.active_subscription.reload.plan_id).to eq(free_plan.id)

    migration = described_class.new
    migration.suppress_messages { migration.up }

    expect(divergent_user.active_subscription.reload.plan_id).to eq(enterprise_plan.id)
    expect(consistent_user.active_subscription.reload.plan_id).to eq(pro_plan.id)

    expect(divergent_user.plan_change_logs.count).to eq(1)
    expect(consistent_user.plan_change_logs.count).to eq(0)

    log = divergent_user.plan_change_logs.first
    expect(log.from_plan).to eq(free_plan)
    expect(log.to_plan).to eq(enterprise_plan)
    expect(log.changed_by).to be_nil
    expect(log.source).to eq("system")
    expect(log.reason).to eq("Reconciliação automática de divergência entre usuário e assinatura (PEND-01)")
    expect(log.custom_features_cleared).to be false
    expect(log.previous_price_cents).to eq(0)
    expect(log.new_price_cents).to eq(7990)
    expect(log.metadata).to include("reconciled" => true, "reference" => "PEND-01", "provider" => "manual")

    # Idempotência: executar novamente não duplica logs
    migration.suppress_messages { migration.up }
    expect(divergent_user.plan_change_logs.count).to eq(1)
  end
end
