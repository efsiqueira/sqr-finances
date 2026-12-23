# frozen_string_literal: true

class RecurrenceSummaryService
  WEEKS_PER_YEAR = BigDecimal("52")
  MONTHS_PER_YEAR = BigDecimal("12")

  Result = Data.define(
    :total_count,
    :active_count,
    :monthly_income,
    :monthly_expense,
    :has_non_monthly
  )

  def self.call(user:)
    new(user).call
  end

  def initialize(user)
    @user = user
  end

  def call
    return empty_result unless @user

    rows = @user.recurrences
      .not_deleted
      .group(:transaction_type, :frequency, :active)
      .pluck(
        :transaction_type,
        :frequency,
        :active,
        Arel.sql("COUNT(*)"),
        Arel.sql("COALESCE(SUM(amount), 0)")
      )

    total_count = 0
    active_count = 0
    monthly_income = BigDecimal("0")
    monthly_expense = BigDecimal("0")
    has_non_monthly = false

    rows.each do |transaction_type, frequency, active, count, raw_sum|
      group_count = count.to_i
      total_count += group_count
      next unless active

      active_count += group_count
      has_non_monthly = true if frequency != "monthly"

      normalized = normalize_to_monthly(raw_sum.to_d, frequency)
      if transaction_type == "income"
        monthly_income += normalized
      elsif transaction_type == "expense"
        monthly_expense += normalized
      end
    end

    Result.new(
      total_count: total_count,
      active_count: active_count,
      monthly_income: monthly_income.round(2),
      monthly_expense: monthly_expense.round(2),
      has_non_monthly: has_non_monthly
    )
  end

  private

  def normalize_to_monthly(amount, frequency)
    case frequency
    when "weekly"
      (amount * WEEKS_PER_YEAR) / MONTHS_PER_YEAR
    when "yearly"
      amount / MONTHS_PER_YEAR
    else
      amount
    end
  end

  def empty_result
    Result.new(
      total_count: 0,
      active_count: 0,
      monthly_income: BigDecimal("0.0"),
      monthly_expense: BigDecimal("0.0"),
      has_non_monthly: false
    )
  end
end
