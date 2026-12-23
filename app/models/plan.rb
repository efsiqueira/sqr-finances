# frozen_string_literal: true

class Plan < ApplicationRecord
  BASE_FEATURES = %w[transactions_and_dashboard].freeze

  AVAILABLE_FEATURES = %w[
    recurrences
    advanced_charts
    export_reports
    unlimited_transactions
    custom_categories
  ].freeze

  COMING_SOON_FEATURES = %w[
    export_reports
    custom_categories
  ].freeze

  has_many :users, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error
  has_many :outgoing_plan_change_logs,
           class_name: "PlanChangeLog",
           foreign_key: :from_plan_id,
           dependent: :restrict_with_error,
           inverse_of: :from_plan
  has_many :incoming_plan_change_logs,
           class_name: "PlanChangeLog",
           foreign_key: :to_plan_id,
           dependent: :restrict_with_error,
           inverse_of: :to_plan

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(sort_order: :asc, id: :asc) }

  normalizes :key, with: ->(k) { k.to_s.strip.downcase }

  validates :name, presence: true, length: { maximum: 100 }
  validates :key, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 50 }
  validates :price_cents, numericality: { greater_than_or_equal_to: 0 }
  validates :sort_order, numericality: { only_integer: true }
  validates :active, inclusion: { in: [ true, false ] }
  validate :validate_features_format
  validate :validate_limits_format

  def self.default_plan
    find_by(key: "free") || ordered.first || create_default_free_plan!
  end

  def self.free
    find_by(key: "free")
  end

  def self.pro
    find_by(key: "pro")
  end

  def self.enterprise
    find_by(key: "enterprise")
  end

  def self.coming_soon_feature?(feature_key)
    COMING_SOON_FEATURES.include?(feature_key.to_s)
  end

  def self.all_feature_keys
    BASE_FEATURES + AVAILABLE_FEATURES
  end

  def self.total_features_count
    all_feature_keys.size
  end

  def self.create_default_free_plan!
    create!(
      name: "Free",
      key: "free",
      price_cents: 0,
      description: "Plano essencial para controle financeiro diário",
      features: [],
      active: true,
      sort_order: 10,
      limits: {}
    )
  end

  def free?
    key == "free"
  end

  def pro?
    key == "pro"
  end

  def enterprise?
    key == "enterprise"
  end

  def has_feature?(feature_key)
    return false if feature_key.blank?

    features.map(&:to_s).include?(feature_key.to_s)
  end

  def ordered_features
    AVAILABLE_FEATURES & Array(features).map(&:to_s)
  end

  def included_features_count
    BASE_FEATURES.size + ordered_features.size
  end

  def price
    price_cents / 100.0
  end

  private

  def validate_features_format
    unless features.is_a?(Array)
      errors.add(:features, :invalid)
      return
    end

    invalid_features = features.map(&:to_s) - AVAILABLE_FEATURES
    return if invalid_features.empty?

    errors.add(:features, "contém funcionalidades desconhecidas: #{invalid_features.join(', ')}")
  end

  def validate_limits_format
    return if limits.is_a?(Hash)

    errors.add(:limits, :invalid)
  end
end
