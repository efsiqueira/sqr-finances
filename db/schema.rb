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

ActiveRecord::Schema[8.0].define(version: 2026_11_05_212500) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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
    t.check_constraint "transaction_type::text = 'income'::text AND payment_method IS NULL OR transaction_type::text = 'expense'::text AND payment_method IS NOT NULL AND (payment_method::text = ANY (ARRAY['pix'::character varying, 'debit'::character varying, 'boleto'::character varying, 'cash'::character varying]::text[]))", name: "chk_payment_method"
    t.check_constraint "transaction_type::text = ANY (ARRAY['income'::character varying, 'expense'::character varying]::text[])", name: "chk_transaction_type"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", limit: 150, null: false
    t.string "username", limit: 50, null: false
    t.string "email", limit: 255, null: false
    t.string "password_digest", limit: 255, null: false
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.datetime "updated_at", default: -> { "now()" }, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "transactions", "users", on_delete: :cascade
end
