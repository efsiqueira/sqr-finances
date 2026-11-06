# frozen_string_literal: true

class RecurrenceExecution < ApplicationRecord
  belongs_to :recurrence
  belongs_to :financial_transaction,
             class_name: "Transaction",
             foreign_key: :transaction_id,
             optional: true,
             inverse_of: :recurrence_execution

  validates :scheduled_for, presence: true, uniqueness: { scope: :recurrence_id }

  scope :chronological, -> { order(scheduled_for: :desc) }

  def transaction_record
    financial_transaction
  end

  def transaction_record=(record)
    self.financial_transaction = record
  end

  def transaction(&block)
    if block_given?
      self.class.transaction(&block)
    else
      financial_transaction
    end
  end

  def transaction=(record)
    self.financial_transaction = record
  end
end
