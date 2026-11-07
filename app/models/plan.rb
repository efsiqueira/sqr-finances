# frozen_string_literal: true

class Plan < ApplicationRecord
  AVAILABLE_FEATURES = %w[
    recurrences
    advanced_charts
    export_reports
    unlimited_transactions
    custom_categories
  ].freeze

  has_many :users, dependent: :restrict_with_error

  normalizes :key, with: ->(k) { k.to_s.strip.downcase }

  validates :name, presence: true, length: { maximum: 100 }
  validates :key, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 50 }
  validates :price_cents, numericality: { greater_than_or_equal_to: 0 }
  validate :validate_features_format

  def self.default_plan
    find_by(key: "free") || order(:id).first || create_default_free_plan!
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

  def self.create_default_free_plan!
    create!(
      name: "Free",
      key: "free",
      price_cents: 0,
      description: "Plano essencial para controle financeiro diário",
      features: []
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
end
