# frozen_string_literal: true

class PlanChangeLog < ApplicationRecord
  SOURCES = %w[self_service admin webhook system].freeze
  MAX_REASON_LENGTH = 500

  belongs_to :user
  belongs_to :subscription, optional: true
  belongs_to :from_plan, class_name: "Plan", inverse_of: :outgoing_plan_change_logs
  belongs_to :to_plan, class_name: "Plan", inverse_of: :incoming_plan_change_logs
  belongs_to :changed_by, class_name: "User", optional: true, inverse_of: :authored_plan_change_logs

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  validates :source, presence: true, inclusion: { in: SOURCES }, length: { maximum: 20 }
  validates :reason, presence: true, if: :admin_source?
  validates :reason, length: { maximum: MAX_REASON_LENGTH }, allow_blank: true
  validates :custom_features_cleared, inclusion: { in: [ true, false ] }
  validates :previous_price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :new_price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :validate_metadata_format

  def readonly?
    persisted?
  end

  def admin_source?
    source == "admin"
  end

  def self_service_source?
    source == "self_service"
  end

  private

  def validate_metadata_format
    return if metadata.is_a?(Hash)

    errors.add(:metadata, :invalid)
  end
end
