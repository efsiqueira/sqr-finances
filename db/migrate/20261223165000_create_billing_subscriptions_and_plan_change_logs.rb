# frozen_string_literal: true

class CreateBillingSubscriptionsAndPlanChangeLogs < ActiveRecord::Migration[8.0]
  def up
    add_column :plans, :active, :boolean, null: false, default: true
    add_column :plans, :sort_order, :integer, null: false, default: 0
    add_column :plans, :limits, :jsonb, null: false, default: {}
    add_index :plans, %i[active sort_order]

    execute <<~SQL.squish
      UPDATE plans
      SET sort_order = CASE key
        WHEN 'free' THEN 10
        WHEN 'pro' THEN 20
        WHEN 'enterprise' THEN 30
        ELSE sort_order
      END
      WHERE key IN ('free', 'pro', 'enterprise')
    SQL

    create_table :subscriptions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :plan, null: false, foreign_key: { on_delete: :restrict }
      t.string :status, limit: 30, null: false, default: "active"
      t.string :provider, limit: 50, null: false, default: "manual"
      t.string :external_subscription_id, limit: 120
      t.datetime :current_period_starts_at, null: false
      t.datetime :current_period_ends_at
      t.datetime :canceled_at

      t.timestamps
    end

    add_check_constraint :subscriptions,
                         "status IN ('active', 'trialing', 'pending_payment', 'past_due', 'canceled')",
                         name: "chk_subscriptions_status"
    add_index :subscriptions,
              :user_id,
              unique: true,
              where: "status IN ('active', 'trialing', 'pending_payment', 'past_due')",
              name: "uq_subscriptions_user_active"
    add_index :subscriptions,
              %i[provider external_subscription_id],
              unique: true,
              where: "external_subscription_id IS NOT NULL",
              name: "uq_subscriptions_provider_external_id"

    execute <<~SQL.squish
      INSERT INTO subscriptions (
        user_id,
        plan_id,
        status,
        provider,
        current_period_starts_at,
        created_at,
        updated_at
      )
      SELECT
        u.id,
        COALESCE(u.plan_id, (SELECT id FROM plans WHERE key = 'free' LIMIT 1)),
        'active',
        'manual',
        COALESCE(u.created_at, NOW()),
        NOW(),
        NOW()
      FROM users u
      WHERE COALESCE(u.plan_id, (SELECT id FROM plans WHERE key = 'free' LIMIT 1)) IS NOT NULL
        AND NOT EXISTS (
          SELECT 1
          FROM subscriptions s
          WHERE s.user_id = u.id
            AND s.status IN ('active', 'trialing', 'pending_payment', 'past_due')
        )
    SQL

    create_table :plan_change_logs do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :subscription, null: true, foreign_key: { on_delete: :nullify }
      t.references :from_plan, null: false, foreign_key: { to_table: :plans, on_delete: :restrict }
      t.references :to_plan, null: false, foreign_key: { to_table: :plans, on_delete: :restrict }
      t.references :changed_by, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :source, limit: 20, null: false
      t.text :reason
      t.boolean :custom_features_cleared, null: false, default: false
      t.integer :previous_price_cents, null: false, default: 0
      t.integer :new_price_cents, null: false, default: 0
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false, default: -> { "now()" }
    end

    add_check_constraint :plan_change_logs,
                         "source IN ('self_service', 'admin', 'webhook', 'system')",
                         name: "chk_plan_change_logs_source"
    add_check_constraint :plan_change_logs,
                         "previous_price_cents >= 0 AND new_price_cents >= 0",
                         name: "chk_plan_change_logs_prices"
    add_check_constraint :plan_change_logs,
                         "reason IS NULL OR char_length(reason) <= 500",
                         name: "chk_plan_change_logs_reason_length"
    add_index :plan_change_logs,
              %i[user_id created_at],
              order: { created_at: :desc },
              name: "idx_plan_change_logs_user_created_at"
  end

  def down
    drop_table :plan_change_logs
    drop_table :subscriptions
    remove_index :plans, %i[active sort_order]
    remove_column :plans, :limits
    remove_column :plans, :sort_order
    remove_column :plans, :active
  end
end
