# frozen_string_literal: true

class CreateRecurrences < ActiveRecord::Migration[8.0]
  def change
    create_table :recurrences do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :title, limit: 120, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.string :transaction_type, limit: 10, null: false
      t.string :payment_method, limit: 20
      t.string :frequency, limit: 15, null: false
      t.date :start_date, null: false
      t.date :end_date
      t.boolean :active, null: false, default: true
      t.datetime :deleted_at

      t.timestamps null: false, default: -> { "NOW()" }
    end

    add_index :recurrences, %i[user_id active],
              where: "deleted_at IS NULL",
              name: "idx_recurrences_user_active"

    add_check_constraint :recurrences, "amount > 0", name: "chk_rec_amount"
    add_check_constraint :recurrences, "transaction_type IN ('income', 'expense')", name: "chk_rec_transaction_type"
    add_check_constraint :recurrences, "frequency IN ('weekly', 'monthly', 'yearly')", name: "chk_rec_frequency"
    add_check_constraint :recurrences,
                         "(transaction_type = 'income' AND payment_method IS NULL) OR (transaction_type = 'expense' AND payment_method IS NOT NULL AND payment_method IN ('pix', 'debit', 'boleto', 'cash'))",
                         name: "chk_rec_payment_method"
    add_check_constraint :recurrences, "end_date IS NULL OR end_date >= start_date", name: "chk_rec_dates"
  end
end
