# frozen_string_literal: true

class FinancialAggregationService
  Result = Data.define(
    :total_income,
    :total_expense,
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
        "COALESCE(SUM(CASE WHEN transaction_type = 'expense' THEN amount ELSE 0 END), 0) AS expense"
      ).take

    income = period_aggregates.income.to_d
    expense = period_aggregates.expense.to_d
    result = income - expense

    opening_balance = @user.transactions
      .where("occurred_at < ?", @start_date)
      .select(
        "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END), 0) AS balance"
      ).take.balance.to_d

    accumulated_balance = opening_balance + result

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
