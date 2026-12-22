# frozen_string_literal: true

class DashboardChartsService
  Result = Data.define(
    :cash_flow,
    :payment_methods
  )

  CashFlowData = Data.define(
    :labels,
    :income_data,
    :expense_data,
    :has_data,
    :granularity
  )

  PaymentMethodsData = Data.define(
    :labels,
    :keys,
    :amounts,
    :percentages,
    :colors,
    :color_tokens,
    :total,
    :has_data
  )

  METHOD_COLORS = {
    "pix" => "#164EC4",
    "debit" => "#0D7A48",
    "boleto" => "#C93434",
    "cash" => "#B45309"
  }.freeze

  METHOD_COLOR_TOKENS = {
    "pix" => "--chart-donut-1",
    "debit" => "--chart-donut-2",
    "boleto" => "--chart-donut-3",
    "cash" => "--chart-donut-4"
  }.freeze

  DEFAULT_COLOR = "#94A3B8"
  DEFAULT_COLOR_TOKEN = "--chart-donut-4"

  MONTHLY_THRESHOLD_DAYS = 62

  def self.call(user:, start_date:, end_date:)
    new(user, start_date, end_date).call
  end

  def initialize(user, start_date, end_date)
    @user = user
    @start_date = start_date.beginning_of_day
    @end_date = end_date.end_of_day
  end

  def call
    transactions = @user.transactions.where(occurred_at: @start_date..@end_date)

    Result.new(
      cash_flow: build_cash_flow(transactions),
      payment_methods: build_payment_methods(transactions)
    )
  end

  private

  def build_cash_flow(transactions)
    days_count = (@end_date.to_date - @start_date.to_date).to_i + 1
    granularity = days_count > MONTHLY_THRESHOLD_DAYS ? :month : :day

    labels = []
    income_map = Hash.new(0.0)
    expense_map = Hash.new(0.0)

    rows = transactions.pluck(:amount, :transaction_type, :occurred_at)

    if granularity == :month
      current_month = @start_date.to_date.beginning_of_month
      end_month = @end_date.to_date.beginning_of_month

      while current_month <= end_month
        labels << I18n.l(current_month, format: "%b/%y")
        current_month = current_month.next_month
      end

      rows.each do |amount, type, occurred_at|
        month_date = occurred_at.in_time_zone.to_date.beginning_of_month
        label = I18n.l(month_date, format: "%b/%y")
        if type == "income"
          income_map[label] += amount.to_f
        elsif type == "expense"
          expense_map[label] += amount.to_f
        end
      end
    else
      (@start_date.to_date..@end_date.to_date).each do |date|
        labels << date.strftime("%d/%m")
      end

      rows.each do |amount, type, occurred_at|
        date = occurred_at.in_time_zone.to_date
        label = date.strftime("%d/%m")
        if type == "income"
          income_map[label] += amount.to_f
        elsif type == "expense"
          expense_map[label] += amount.to_f
        end
      end
    end

    income_data = labels.map { |lbl| income_map[lbl].round(2) }
    expense_data = labels.map { |lbl| expense_map[lbl].round(2) }
    has_data = income_data.any?(&:positive?) || expense_data.any?(&:positive?)

    CashFlowData.new(
      labels: labels,
      income_data: income_data,
      expense_data: expense_data,
      has_data: has_data,
      granularity: granularity
    )
  end

  def build_payment_methods(transactions)
    expense_rows = transactions.where(transaction_type: "expense").group(:payment_method).sum(:amount)
    total_expense = expense_rows.values.sum(BigDecimal("0.0")).to_f

    labels = []
    keys = []
    amounts = []
    percentages = []
    colors = []
    color_tokens = []

    Transaction::PAYMENT_METHODS.each do |method|
      amount = (expense_rows[method] || 0).to_f
      next unless amount.positive?

      keys << method
      labels << I18n.t("transactions.payment_methods.#{method}", default: method.titleize)
      amounts << amount.round(2)
      percentages << (total_expense.positive? ? ((amount / total_expense) * 100).round(1) : 0.0)
      colors << METHOD_COLORS.fetch(method, DEFAULT_COLOR)
      color_tokens << METHOD_COLOR_TOKENS.fetch(method, DEFAULT_COLOR_TOKEN)
    end

    PaymentMethodsData.new(
      labels: labels,
      keys: keys,
      amounts: amounts,
      percentages: percentages,
      colors: colors,
      color_tokens: color_tokens,
      total: total_expense.round(2),
      has_data: total_expense.positive?
    )
  end
end
