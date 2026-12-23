# frozen_string_literal: true

class User < ApplicationRecord
  has_secure_password

  belongs_to :plan, optional: true

  has_many :transactions, dependent: :destroy
  has_many :recurrences, dependent: :destroy
  has_many :subscriptions, dependent: :destroy
  has_one :active_subscription,
          -> { where(status: Subscription::ACTIVE_STATUSES).order(created_at: :desc, id: :desc) },
          class_name: "Subscription",
          inverse_of: :user
  has_many :plan_change_logs, dependent: :delete_all
  has_many :authored_plan_change_logs,
           class_name: "PlanChangeLog",
           foreign_key: :changed_by_id,
           dependent: :nullify,
           inverse_of: :changed_by

  before_validation :assign_default_plan, on: :create
  after_create :ensure_initial_subscription

  scope :admins, -> { where(admin: true) }
  scope :regular, -> { where(admin: false) }
  scope :search, lambda { |term|
    return all if term.blank?

    cleaned = term.to_s.strip.downcase
    where("LOWER(name) LIKE :query OR LOWER(username) LIKE :query OR LOWER(email) LIKE :query", query: "%#{cleaned}%")
  }

  normalizes :email, with: ->(email) { email.to_s.strip.downcase }
  normalizes :username, with: ->(username) { username.to_s.strip.downcase }
  normalizes :name, with: ->(name) { name.to_s.strip }

  validates :name, presence: true, length: { maximum: 150 }
  validates :username,
            presence: true,
            length: { minimum: 3, maximum: 50 },
            format: { with: /\A[a-z0-9_.]+\z/, message: :invalid_format },
            uniqueness: { case_sensitive: false }
  validates :email,
            presence: true,
            length: { maximum: 255 },
            format: { with: URI::MailTo::EMAIL_REGEXP },
            uniqueness: { case_sensitive: false }
  validates :password, length: { minimum: 8 }, if: -> { !strong_password_required? && (new_record? || !password.nil?) }
  validates :password_confirmation, presence: true, if: -> { password.present? }
  validate :validate_strong_password, if: -> { strong_password_required? && (new_record? || !password.nil?) }

  def self.strong_password_required?
    Rails.env.production?
  end

  def strong_password_required?
    self.class.strong_password_required?
  end

  def initials
    parts = name.to_s.strip.split(/\s+/)
    return "" if parts.empty?
    return parts.first[0].upcase if parts.size == 1

    "#{parts.first[0]}#{parts.last[0]}".upcase
  end

  def self.authenticate_by_login(login, password)
    normalized = login.to_s.strip.downcase
    return nil if normalized.blank? || password.blank?

    user = find_by("email = :login OR username = :login", login: normalized)
    user&.authenticate(password) || nil
  end

  def plan
    super || Plan.default_plan
  end

  def can_use_feature?(feature_key)
    key = feature_key.to_s
    return false unless Plan::AVAILABLE_FEATURES.include?(key)

    if custom_features.present? && custom_features.key?(key)
      return ActiveModel::Type::Boolean.new.cast(custom_features[key])
    end

    plan&.has_feature?(key) || false
  end

  def custom_features_override?
    custom_features.present?
  end

  def custom_features=(value)
    if value.is_a?(Array)
      hash = Plan::AVAILABLE_FEATURES.index_with { |f| value.map(&:to_s).include?(f) }
      super(hash)
    elsif value.is_a?(Hash) || value.is_a?(ActionController::Parameters)
      cleaned = {}
      value.each do |k, v|
        k_str = k.to_s
        next unless Plan::AVAILABLE_FEATURES.include?(k_str)

        cleaned[k_str] = ActiveModel::Type::Boolean.new.cast(v)
      end
      super(cleaned)
    elsif value.blank?
      super({})
    else
      super
    end
  end

  private

  def assign_default_plan
    self.plan_id ||= Plan.default_plan&.id
  end

  def ensure_initial_subscription
    return if subscriptions.active_lifecycle.exists?

    target_plan = plan
    return if target_plan.nil?

    subscription = subscriptions.create!(
      plan: target_plan,
      status: "active",
      provider: Subscription::DEFAULT_PROVIDER,
      current_period_starts_at: created_at || Time.current
    )
    association(:active_subscription).target = subscription
  end

  def validate_strong_password
    return if password.blank?

    valid = password.length >= 10 &&
            password.match?(/[A-Z]/) &&
            password.match?(/[^A-Za-z0-9]/)

    return if valid

    errors.add(:password, :strong_password)
  end
end
