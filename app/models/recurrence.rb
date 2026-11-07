# frozen_string_literal: true

class Recurrence < ApplicationRecord
  TRANSACTION_TYPES = %w[income expense].freeze
  PAYMENT_METHODS   = %w[pix debit boleto cash].freeze
  FREQUENCIES       = %w[weekly monthly yearly].freeze

  belongs_to :user
  has_many :recurrence_executions, dependent: :restrict_with_exception

  normalizes :title, with: ->(title) { title.to_s.strip }
  normalizes :payment_method, with: ->(method) { method.presence }

  before_validation :clear_payment_method_for_income

  validates :title, presence: true, length: { maximum: 120 }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :transaction_type, presence: true, inclusion: { in: TRANSACTION_TYPES }
  validates :frequency, presence: true, inclusion: { in: FREQUENCIES }
  validates :start_date, presence: true
  validates :payment_method, presence: true, inclusion: { in: PAYMENT_METHODS }, if: :expense?
  validates :payment_method, absence: true, if: :income?
  validate  :end_date_after_or_equal_to_start_date

  scope :not_deleted, -> { where(deleted_at: nil) }
  scope :active, -> { not_deleted.where(active: true) }

  def income?
    transaction_type == "income"
  end

  def expense?
    transaction_type == "expense"
  end

  def deleted?
    deleted_at.present?
  end

  def soft_delete!
    update!(active: false, deleted_at: Time.current)
  end

  private

  def clear_payment_method_for_income
    self.payment_method = nil if income?
  end

  def end_date_after_or_equal_to_start_date
    return if end_date.blank? || start_date.blank?

    return unless end_date < start_date

    errors.add(:end_date, :greater_than_or_equal_to_start_date, message: I18n.t("activerecord.errors.models.recurrence.attributes.end_date.greater_than_or_equal_to_start_date", default: "deve ser maior ou igual à data de início"))
  end
end
