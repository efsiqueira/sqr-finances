# frozen_string_literal: true

class Transaction < ApplicationRecord
  TRANSACTION_TYPES = %w[income expense].freeze
  PAYMENT_METHODS   = %w[pix debit boleto cash].freeze

  belongs_to :user
  has_one :recurrence_execution, dependent: :nullify

  normalizes :title, with: ->(title) { title.to_s.strip }
  normalizes :payment_method, with: ->(method) { method.presence }

  before_validation :clear_payment_method_for_income

  validates :title, presence: true, length: { maximum: 120 }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :transaction_type, presence: true, inclusion: { in: TRANSACTION_TYPES }
  validates :occurred_at, presence: true
  validates :payment_method, presence: true, inclusion: { in: PAYMENT_METHODS }, if: :expense?
  validates :payment_method, absence: true, if: :income?

  scope :in_period, ->(start_date, end_date) { where(occurred_at: start_date.beginning_of_day..end_date.end_of_day) }
  scope :chronological, -> { order(occurred_at: :desc) }

  def income?
    transaction_type == "income"
  end

  def expense?
    transaction_type == "expense"
  end

  private

  def clear_payment_method_for_income
    self.payment_method = nil if income?
  end
end
