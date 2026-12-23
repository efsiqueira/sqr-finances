# frozen_string_literal: true

class Subscription < ApplicationRecord
  STATUSES = %w[active trialing pending_payment past_due canceled].freeze
  ACTIVE_STATUSES = %w[active trialing pending_payment past_due].freeze
  DEFAULT_PROVIDER = "manual"

  belongs_to :user
  belongs_to :plan

  has_many :plan_change_logs, dependent: :nullify

  scope :active_lifecycle, -> { where(status: ACTIVE_STATUSES) }
  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  before_validation :assign_defaults, on: :create

  validates :status, presence: true, inclusion: { in: STATUSES }, length: { maximum: 30 }
  validates :provider, presence: true, length: { maximum: 50 }
  validates :external_subscription_id, length: { maximum: 120 }, allow_nil: true
  validates :current_period_starts_at, presence: true
  validates :user_id,
            uniqueness: { conditions: -> { where(status: ACTIVE_STATUSES) } },
            if: :active_lifecycle?

  def active?
    status == "active"
  end

  def canceled?
    status == "canceled"
  end

  def active_lifecycle?
    ACTIVE_STATUSES.include?(status)
  end

  private

  def assign_defaults
    self.status = status.presence || "active"
    self.provider = provider.presence || DEFAULT_PROVIDER
    self.current_period_starts_at ||= Time.current
  end
end
