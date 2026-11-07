# frozen_string_literal: true

class CreatePlansAndAddPlanToUsers < ActiveRecord::Migration[8.0]
  def up
    create_table :plans do |t|
      t.string :name, null: false
      t.string :key, null: false
      t.integer :price_cents, default: 0, null: false
      t.string :description
      t.jsonb :features, default: [], null: false

      t.timestamps
    end

    add_index :plans, :key, unique: true
    add_check_constraint :plans, "price_cents >= 0", name: "chk_plans_price_cents"

    add_reference :users, :plan, foreign_key: true, index: true
    add_column :users, :custom_features, :jsonb, default: {}, null: false

    now = Time.current
    default_plans = [
      {
        name: "Free",
        key: "free",
        price_cents: 0,
        description: "Plano essencial para controle financeiro diário",
        features: "[]",
        created_at: now,
        updated_at: now
      },
      {
        name: "Pro",
        key: "pro",
        price_cents: 2990,
        description: "Recursos avançados para gestão financeira completa",
        features: '["recurrences", "advanced_charts", "export_reports"]',
        created_at: now,
        updated_at: now
      },
      {
        name: "Enterprise",
        key: "enterprise",
        price_cents: 7990,
        description: "Poder total com ferramentas analíticas e personalização",
        features: '["recurrences", "advanced_charts", "export_reports", "unlimited_transactions", "custom_categories"]',
        created_at: now,
        updated_at: now
      }
    ]

    default_plans.each do |p|
      execute <<-SQL.squish
        INSERT INTO plans (name, key, price_cents, description, features, created_at, updated_at)
        VALUES (#{ActiveRecord::Base.connection.quote(p[:name])},
                #{ActiveRecord::Base.connection.quote(p[:key])},
                #{p[:price_cents]},
                #{ActiveRecord::Base.connection.quote(p[:description])},
                #{ActiveRecord::Base.connection.quote(p[:features])}::jsonb,
                #{ActiveRecord::Base.connection.quote(p[:created_at])},
                #{ActiveRecord::Base.connection.quote(p[:updated_at])})
        ON CONFLICT (key) DO NOTHING;
      SQL
    end

    execute <<-SQL.squish
      UPDATE users
      SET plan_id = (SELECT id FROM plans WHERE key = 'free' LIMIT 1)
      WHERE plan_id IS NULL;
    SQL
  end

  def down
    remove_column :users, :custom_features
    remove_reference :users, :plan, foreign_key: true
    drop_table :plans
  end
end
