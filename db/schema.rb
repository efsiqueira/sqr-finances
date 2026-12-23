# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_23_182000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "flipper_features", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.string "feature_key", null: false
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "plan_change_logs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "subscription_id"
    t.bigint "from_plan_id", null: false
    t.bigint "to_plan_id", null: false
    t.bigint "changed_by_id"
    t.string "source", limit: 20, null: false
    t.text "reason"
    t.boolean "custom_features_cleared", default: false, null: false
    t.integer "previous_price_cents", default: 0, null: false
    t.integer "new_price_cents", default: 0, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.index ["changed_by_id"], name: "index_plan_change_logs_on_changed_by_id"
    t.index ["from_plan_id"], name: "index_plan_change_logs_on_from_plan_id"
    t.index ["subscription_id"], name: "index_plan_change_logs_on_subscription_id"
    t.index ["to_plan_id"], name: "index_plan_change_logs_on_to_plan_id"
    t.index ["user_id", "created_at"], name: "idx_plan_change_logs_user_created_at", order: { created_at: :desc }
    t.index ["user_id"], name: "index_plan_change_logs_on_user_id"
    t.check_constraint "previous_price_cents >= 0 AND new_price_cents >= 0", name: "chk_plan_change_logs_prices"
    t.check_constraint "reason IS NULL OR char_length(reason) <= 500", name: "chk_plan_change_logs_reason_length"
    t.check_constraint "source::text = ANY (ARRAY['self_service'::character varying::text, 'admin'::character varying::text, 'webhook'::character varying::text, 'system'::character varying::text])", name: "chk_plan_change_logs_source"
  end

  create_table "plans", force: :cascade do |t|
    t.string "name", null: false
    t.string "key", null: false
    t.integer "price_cents", default: 0, null: false
    t.string "description"
    t.jsonb "features", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", default: true, null: false
    t.integer "sort_order", default: 0, null: false
    t.jsonb "limits", default: {}, null: false
    t.index ["active", "sort_order"], name: "index_plans_on_active_and_sort_order"
    t.index ["key"], name: "index_plans_on_key", unique: true
    t.check_constraint "price_cents >= 0", name: "chk_plans_price_cents"
  end

  create_table "recurrence_executions", force: :cascade do |t|
    t.bigint "recurrence_id", null: false
    t.bigint "transaction_id"
    t.date "scheduled_for", null: false
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.index ["recurrence_id", "scheduled_for"], name: "uq_recurrence_cycle", unique: true
    t.index ["recurrence_id"], name: "index_recurrence_executions_on_recurrence_id"
    t.index ["transaction_id"], name: "index_recurrence_executions_on_transaction_id"
  end

  create_table "recurrences", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", limit: 120, null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.string "transaction_type", limit: 10, null: false
    t.string "payment_method", limit: 20
    t.string "frequency", limit: 15, null: false
    t.date "start_date", null: false
    t.date "end_date"
    t.boolean "active", default: true, null: false
    t.datetime "deleted_at"
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.datetime "updated_at", default: -> { "now()" }, null: false
    t.index ["user_id", "active"], name: "idx_recurrences_user_active", where: "(deleted_at IS NULL)"
    t.index ["user_id"], name: "index_recurrences_on_user_id"
    t.check_constraint "amount > 0::numeric", name: "chk_rec_amount"
    t.check_constraint "end_date IS NULL OR end_date >= start_date", name: "chk_rec_dates"
    t.check_constraint "frequency::text = ANY (ARRAY['weekly'::character varying::text, 'monthly'::character varying::text, 'yearly'::character varying::text])", name: "chk_rec_frequency"
    t.check_constraint "transaction_type::text = 'income'::text AND payment_method IS NULL OR transaction_type::text = 'expense'::text AND payment_method IS NOT NULL AND (payment_method::text = ANY (ARRAY['pix'::character varying::text, 'debit'::character varying::text, 'boleto'::character varying::text, 'cash'::character varying::text]))", name: "chk_rec_payment_method"
    t.check_constraint "transaction_type::text = ANY (ARRAY['income'::character varying::text, 'expense'::character varying::text])", name: "chk_rec_transaction_type"
  end

  create_table "subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "plan_id", null: false
    t.string "status", limit: 30, default: "active", null: false
    t.string "provider", limit: 50, default: "manual", null: false
    t.string "external_subscription_id", limit: 120
    t.datetime "current_period_starts_at", null: false
    t.datetime "current_period_ends_at"
    t.datetime "canceled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["plan_id"], name: "index_subscriptions_on_plan_id"
    t.index ["provider", "external_subscription_id"], name: "uq_subscriptions_provider_external_id", unique: true, where: "(external_subscription_id IS NOT NULL)"
    t.index ["user_id"], name: "index_subscriptions_on_user_id"
    t.index ["user_id"], name: "uq_subscriptions_user_active", unique: true, where: "((status)::text = ANY (ARRAY[('active'::character varying)::text, ('trialing'::character varying)::text, ('pending_payment'::character varying)::text, ('past_due'::character varying)::text]))"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'trialing'::character varying::text, 'pending_payment'::character varying::text, 'past_due'::character varying::text, 'canceled'::character varying::text])", name: "chk_subscriptions_status"
  end

  create_table "transactions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", limit: 120, null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.string "transaction_type", limit: 10, null: false
    t.string "payment_method", limit: 20
    t.datetime "occurred_at", null: false
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.datetime "updated_at", default: -> { "now()" }, null: false
    t.index ["user_id", "occurred_at"], name: "idx_transactions_user_date", order: { occurred_at: :desc }
    t.index ["user_id"], name: "index_transactions_on_user_id"
    t.check_constraint "amount > 0::numeric", name: "chk_positive_amount"
    t.check_constraint "transaction_type::text = 'income'::text AND payment_method IS NULL OR transaction_type::text = 'expense'::text AND payment_method IS NOT NULL AND (payment_method::text = ANY (ARRAY['pix'::character varying::text, 'debit'::character varying::text, 'boleto'::character varying::text, 'cash'::character varying::text]))", name: "chk_payment_method"
    t.check_constraint "transaction_type::text = ANY (ARRAY['income'::character varying::text, 'expense'::character varying::text])", name: "chk_transaction_type"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", limit: 150, null: false
    t.string "username", limit: 50, null: false
    t.string "email", limit: 255, null: false
    t.string "password_digest", limit: 255, null: false
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.datetime "updated_at", default: -> { "now()" }, null: false
    t.boolean "admin", default: false, null: false
    t.bigint "plan_id"
    t.jsonb "custom_features", default: {}, null: false
    t.index ["admin"], name: "index_users_on_admin"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["plan_id"], name: "index_users_on_plan_id"
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "plan_change_logs", "plans", column: "from_plan_id", on_delete: :restrict
  add_foreign_key "plan_change_logs", "plans", column: "to_plan_id", on_delete: :restrict
  add_foreign_key "plan_change_logs", "subscriptions", on_delete: :nullify
  add_foreign_key "plan_change_logs", "users", column: "changed_by_id", on_delete: :nullify
  add_foreign_key "plan_change_logs", "users", on_delete: :cascade
  add_foreign_key "recurrence_executions", "recurrences", on_delete: :restrict
  add_foreign_key "recurrence_executions", "transactions", on_delete: :nullify
  add_foreign_key "recurrences", "users", on_delete: :cascade
  add_foreign_key "subscriptions", "plans", on_delete: :restrict
  add_foreign_key "subscriptions", "users", on_delete: :cascade
  add_foreign_key "transactions", "users", on_delete: :cascade
  add_foreign_key "users", "plans"
end
