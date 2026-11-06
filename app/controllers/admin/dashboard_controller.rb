# frozen_string_literal: true

module Admin
  class DashboardController < BaseController
    def index
      @total_users = User.count
      @new_users_count = User.where("created_at >= ?", 30.days.ago).count
      @admins_count = User.admins.count

      @total_transactions = Transaction.count
      @total_volume = Transaction.sum(:amount)
      @total_income = Transaction.where(transaction_type: "income").sum(:amount)
      @total_expense = Transaction.where(transaction_type: "expense").sum(:amount)

      @active_recurrences = Recurrence.not_deleted.where(active: true).count
      @total_recurrences = Recurrence.not_deleted.count

      @recent_users = User.order(created_at: :desc).limit(5)
      @recent_transactions = Transaction.includes(:user).order(occurred_at: :desc).limit(5)

      @sidekiq_stats = load_sidekiq_stats
    end

    private

    def load_sidekiq_stats
      Sidekiq::Stats.new
    rescue StandardError => e
      Rails.logger.warn("Could not load Sidekiq stats: #{e.message}")
      nil
    end
  end
end
