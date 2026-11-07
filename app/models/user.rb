# frozen_string_literal: true

class User < ApplicationRecord
  has_secure_password

  has_many :transactions, dependent: :destroy
  has_many :recurrences, dependent: :destroy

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
            format: { with: /\A[a-z0-9_.]+\z/, message: "permite apenas letras, números, ponto e sublinhado" },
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

  private

  def validate_strong_password
    return if password.blank?

    valid = password.length >= 10 &&
            password.match?(/[A-Z]/) &&
            password.match?(/[^A-Za-z0-9]/)

    return if valid

    errors.add(:password, "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial")
  end
end
