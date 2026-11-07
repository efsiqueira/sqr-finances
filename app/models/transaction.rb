# frozen_string_literal: true

class Transaction < ApplicationRecord
  TRANSACTION_TYPES = %w[income expense].freeze
  PAYMENT_METHODS   = %w[pix debit boleto cash].freeze
  SORT_OPTIONS      = %w[date_desc date_asc amount_desc amount_asc title_asc title_desc].freeze
  GROUP_OPTIONS     = %w[none day month].freeze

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

  scope :filter_by_type, ->(type) {
    return all if type.blank? || type == "all"

    where(transaction_type: type) if TRANSACTION_TYPES.include?(type)
  }

  scope :filter_by_payment_method, ->(method) {
    return all if method.blank? || method == "all"

    where(payment_method: method) if PAYMENT_METHODS.include?(method)
  }

  scope :search_by_title, ->(query) {
    return all if query.blank?

    where("LOWER(transactions.title) LIKE ?", "%#{sanitize_sql_like(query.to_s.strip.downcase)}%")
  }

  scope :sorted_by, ->(sort_option) {
    case sort_option
    when "date_asc"
      order(occurred_at: :asc, id: :asc)
    when "amount_desc"
      order(amount: :desc, occurred_at: :desc, id: :desc)
    when "amount_asc"
      order(amount: :asc, occurred_at: :asc, id: :asc)
    when "title_asc"
      order(Arel.sql("LOWER(transactions.title) ASC"), occurred_at: :desc, id: :desc)
    when "title_desc"
      order(Arel.sql("LOWER(transactions.title) DESC"), occurred_at: :desc, id: :desc)
    else
      order(occurred_at: :desc, id: :desc)
    end
  }

  def self.filter_and_sort(scope, transaction_type: nil, payment_method: nil, query: nil, sort: nil)
    scope
      .filter_by_type(transaction_type)
      .filter_by_payment_method(payment_method)
      .search_by_title(query)
      .sorted_by(sort)
  end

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
