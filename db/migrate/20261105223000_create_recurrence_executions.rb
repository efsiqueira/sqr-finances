# frozen_string_literal: true

class CreateRecurrenceExecutions < ActiveRecord::Migration[8.0]
  def change
    create_table :recurrence_executions do |t|
      t.references :recurrence, null: false, foreign_key: { on_delete: :restrict }
      t.references :transaction, null: true, foreign_key: { on_delete: :nullify }
      t.date :scheduled_for, null: false
      t.datetime :created_at, null: false, default: -> { "NOW()" }
    end

    add_index :recurrence_executions, %i[recurrence_id scheduled_for],
              unique: true,
              name: "uq_recurrence_cycle"
  end
end
