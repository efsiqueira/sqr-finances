# frozen_string_literal: true

class CreateTransactions < ActiveRecord::Migration[8.0]
  def change
    create_table :transactions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :title, limit: 120, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.string :transaction_type, limit: 10, null: false
      t.string :payment_method, limit: 20
      t.datetime :occurred_at, null: false

      t.timestamps null: false, default: -> { "NOW()" }
    end

    add_index :transactions, %i[user_id occurred_at],
              order: { occurred_at: :desc },
              name: "idx_transactions_user_date"

    add_check_constraint :transactions, "amount > 0", name: "chk_positive_amount"
    add_check_constraint :transactions, "transaction_type IN ('income', 'expense')", name: "chk_transaction_type"
    add_check_constraint :transactions,
                         "(transaction_type = 'income' AND payment_method IS NULL) OR (transaction_type = 'expense' AND payment_method IS NOT NULL AND payment_method IN ('pix', 'debit', 'boleto', 'cash'))",
                         name: "chk_payment_method"
  end
end
