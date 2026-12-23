# frozen_string_literal: true

class ReconcileDivergentUserSubscriptions < ActiveRecord::Migration[8.0]
  RECONCILIATION_REASON = "Reconciliação automática de divergência entre usuário e assinatura (PEND-01)"

  def up
    execute <<~SQL.squish
      WITH divergent AS (
        SELECT
          s.id AS subscription_id,
          s.user_id,
          s.plan_id AS from_plan_id,
          u.plan_id AS to_plan_id,
          s.provider,
          fp.price_cents AS previous_price_cents,
          tp.price_cents AS new_price_cents
        FROM subscriptions s
        INNER JOIN users u ON u.id = s.user_id
        INNER JOIN plans fp ON fp.id = s.plan_id
        INNER JOIN plans tp ON tp.id = u.plan_id
        WHERE s.status IN ('active', 'trialing', 'pending_payment', 'past_due')
          AND u.plan_id IS NOT NULL
          AND s.plan_id <> u.plan_id
      ),
      updated_subscriptions AS (
        UPDATE subscriptions s
        SET
          plan_id = d.to_plan_id,
          updated_at = NOW()
        FROM divergent d
        WHERE s.id = d.subscription_id
        RETURNING
          d.subscription_id,
          d.user_id,
          d.from_plan_id,
          d.to_plan_id,
          d.provider,
          d.previous_price_cents,
          d.new_price_cents
      )
      INSERT INTO plan_change_logs (
        user_id,
        subscription_id,
        from_plan_id,
        to_plan_id,
        changed_by_id,
        source,
        reason,
        custom_features_cleared,
        previous_price_cents,
        new_price_cents,
        metadata,
        created_at
      )
      SELECT
        us.user_id,
        us.subscription_id,
        us.from_plan_id,
        us.to_plan_id,
        NULL,
        'system',
        #{connection.quote(RECONCILIATION_REASON)},
        FALSE,
        us.previous_price_cents,
        us.new_price_cents,
        jsonb_build_object('reconciled', true, 'reference', 'PEND-01', 'provider', us.provider),
        NOW()
      FROM updated_subscriptions us
    SQL
  end

  def down
    # Reconciliação de dados append-only: não reverte logs imutáveis nem reintroduz divergência.
  end
end
