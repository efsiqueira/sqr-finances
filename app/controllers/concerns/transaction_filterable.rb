# frozen_string_literal: true

module TransactionFilterable
  extend ActiveSupport::Concern

  private

  def resolve_transaction_filters(base_scope)
    @transaction_type = Transaction::TRANSACTION_TYPES.include?(params[:transaction_type]) ? params[:transaction_type] : "all"
    @payment_method   = Transaction::PAYMENT_METHODS.include?(params[:payment_method]) ? params[:payment_method] : "all"
    @query            = params[:query].presence
    @sort             = Transaction::SORT_OPTIONS.include?(params[:sort]) ? params[:sort] : "date_desc"
    @group_by         = Transaction::GROUP_OPTIONS.include?(params[:group_by]) ? params[:group_by] : "none"

    Transaction.filter_and_sort(
      base_scope.reorder(nil),
      transaction_type: @transaction_type,
      payment_method: @payment_method,
      query: @query,
      sort: @sort
    )
  end
end
