# frozen_string_literal: true

class DashboardController < ApplicationController
  include PeriodFilterable
  include TransactionFilterable

  def index
    @start_date, @end_date, @period = resolve_period_range
    @metrics = FinancialAggregationService.call(
      user: Current.user,
      start_date: @start_date,
      end_date: @end_date
    )
    filtered_transactions = resolve_transaction_filters(@metrics.transactions)
    @pagination = Pagination.new(filtered_transactions, page: params[:page], per_page: 25)
  end
end
