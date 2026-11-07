# frozen_string_literal: true

class FinancialAggregationService
  Result = Data.define(
    :total_income,
    :total_expense,
    :period_result,
    :accumulated_balance,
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

    accumulated_balance = @user.transactions
      .where("occurred_at <= ?", @end_date)
      .select(
        "COALESCE(SUM(CASE WHEN transaction_type = 'income' THEN amount ELSE -amount END), 0) AS balance"
      ).take.balance.to_d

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
      accumulated_balance: accumulated_balance,
      transactions: transactions,
      cash_flow_chart: chart_results.cash_flow,
      payment_methods_chart: chart_results.payment_methods
    )
  end
end
