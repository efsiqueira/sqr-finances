# frozen_string_literal: true

class FinancialAggregationService
  Result = Data.define(
    :total_income,
    :total_expense,
    :income_count,
    :expense_count,
    :income_variation_pct,
    :expense_variation_pct,
    :active_recurrences_count,
    :period_result,
    :opening_balance,
    :accumulated_balance,
    :balance_sparkline,
    :balance_variation_pct,
    :commitment_percentage,
    :transactions,
    :cash_flow_chart,
    :payment_methods_chart
  )

  def self.call(user:, start_date:, end_date:)
    new(user, start_date, end_date).call
  end

  def initialize(user, start_date, end_date)
    @user = user
    @start_date = start_date.beginning_of_day
    @end_date = end_date.end_of_day
  end

  def call
    period_aggregates = @user.transactions
      .where(occurred_at: @start_date..@end_date)
      .select(
        "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE 0 END), 0) AS income",
        "COALESCE(SUM(CASE WHEN transaction_type = 'expense' THEN amount ELSE 0 END), 0) AS expense",
        "COUNT(CASE WHEN transaction_type = 'income' THEN 1 END) AS income_count",
        "COUNT(CASE WHEN transaction_type = 'expense' THEN 1 END) AS expense_count"
      ).take

    income = period_aggregates.income.to_d
    expense = period_aggregates.expense.to_d
    income_count = period_aggregates.income_count.to_i
    expense_count = period_aggregates.expense_count.to_i
    result = income - expense

    historical_aggregates = fetch_historical_aggregates
    opening_balance = historical_aggregates.opening_balance.to_d
    previous_income = historical_aggregates.previous_income.to_d
    previous_expense = historical_aggregates.previous_expense.to_d

    accumulated_balance = opening_balance + result
    active_recurrences_count = @user.recurrences.not_deleted.where(active: true).count

    transactions = @user.transactions
      .where(occurred_at: @start_date..@end_date)
      .order(occurred_at: :desc)

    chart_results = DashboardChartsService.call(
      user: @user,
      start_date: @start_date,
      end_date: @end_date
    )

    Result.new(
      total_income: income,
      total_expense: expense,
      income_count: income_count,
      expense_count: expense_count,
      income_variation_pct: calculate_period_variation_pct(income, previous_income),
      expense_variation_pct: calculate_period_variation_pct(expense, previous_expense),
      active_recurrences_count: active_recurrences_count,
      period_result: result,
      opening_balance: opening_balance,
      accumulated_balance: accumulated_balance,
      balance_sparkline: build_balance_sparkline(opening_balance, accumulated_balance, chart_results.cash_flow),
      balance_variation_pct: calculate_balance_variation_pct(opening_balance, result),
      commitment_percentage: calculate_commitment_percentage(income, expense),
      transactions: transactions,
      cash_flow_chart: chart_results.cash_flow,
      payment_methods_chart: chart_results.payment_methods
    )
  end

  private

  def fetch_historical_aggregates
    prev_end_date = @start_date.to_date - 1.day
    days_span = (@end_date.to_date - @start_date.to_date).to_i
    prev_start_at = (prev_end_date - days_span.days).beginning_of_day

    prev_income_sql = ActiveRecord::Base.sanitize_sql_array([
      "COALESCE(SUM(CASE WHEN occurred_at >= ? AND transaction_type = 'income' THEN amount ELSE 0 END), 0) AS previous_income",
      prev_start_at
    ])
    prev_expense_sql = ActiveRecord::Base.sanitize_sql_array([
      "COALESCE(SUM(CASE WHEN occurred_at >= ? AND transaction_type = 'expense' THEN amount ELSE 0 END), 0) AS previous_expense",
      prev_start_at
    ])

    @user.transactions
      .where("occurred_at < ?", @start_date)
      .select(
        "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END), 0) AS opening_balance",
        prev_income_sql,
        prev_expense_sql
      ).take
  end

  def calculate_period_variation_pct(current_value, previous_value)
    if previous_value.zero?
      return nil if current_value.zero?

      return 100.0
    end

    (((current_value - previous_value) / previous_value) * 100).round(1).to_f
  end

  def build_balance_sparkline(opening_balance, accumulated_balance, cash_flow)
    bucket_count = cash_flow.labels.size
    return [ opening_balance.round(2).to_f, accumulated_balance.round(2).to_f ].freeze if bucket_count <= 1

    running_balance = opening_balance
    points = Array.new(bucket_count) do |index|
      net_delta = cash_flow.income_data[index].to_d - cash_flow.expense_data[index].to_d
      running_balance += net_delta
      running_balance.round(2).to_f
    end

    points.freeze
  end

  def calculate_balance_variation_pct(opening_balance, period_result)
    if opening_balance.zero?
      return 0.0 if period_result.zero?

      return period_result.positive? ? 100.0 : -100.0
    end

    ((period_result / opening_balance.abs) * 100).round(1).to_f
  end

  def calculate_commitment_percentage(income, expense)
    if income.zero?
      return expense.positive? ? 100.0 : 0.0
    end

    ((expense / income) * 100).round(1).to_f
  end
end
