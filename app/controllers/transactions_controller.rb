# frozen_string_literal: true

class TransactionsController < ApplicationController
  include PeriodFilterable
  include TransactionFilterable

  before_action :set_transaction, only: %i[edit update destroy]

  def new
    @transaction = Current.user.transactions.new(occurred_at: Time.current, transaction_type: "expense")
  end

  def create
    @transaction = Current.user.transactions.new(transaction_params)

    if @transaction.save
      TelemetryService.capture(
        "transaction_created",
        {
          transaction_type: @transaction.transaction_type,
          payment_method: @transaction.payment_method
        }
      )
      load_dashboard_metrics
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to root_path, notice: I18n.t("flash.transactions.created", default: "Movimentação registrada.") }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("transaction_form_container", partial: "transactions/form", locals: { transaction: @transaction }), status: :unprocessable_content
        end
        format.html do
          render partial: "transactions/form", locals: { transaction: @transaction }, status: :unprocessable_content
        end
      end
    end
  end

  def edit; end

  def update
    if @transaction.update(transaction_params)
      TelemetryService.capture(
        "transaction_updated",
        {
          transaction_type: @transaction.transaction_type,
          payment_method: @transaction.payment_method
        }
      )
      load_dashboard_metrics
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to root_path, notice: I18n.t("flash.transactions.updated", default: "Movimentação atualizada.") }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          if params[:inline]
            render turbo_stream: turbo_stream.replace(dom_id(@transaction), partial: "transactions/row", locals: { transaction: @transaction.reload }), status: :unprocessable_content
          else
            render turbo_stream: turbo_stream.update("transaction_form_container", partial: "transactions/form", locals: { transaction: @transaction }), status: :unprocessable_content
          end
        end
        format.html { render :edit, status: :unprocessable_content }
      end
    end
  end

  def destroy
    transaction_type = @transaction.transaction_type
    @transaction.destroy!
    TelemetryService.capture("transaction_deleted", { transaction_type: transaction_type })
    load_dashboard_metrics

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to root_path, status: :see_other, notice: I18n.t("flash.transactions.destroyed", default: "Movimentação excluída.") }
    end
  end

  private

  def set_transaction
    @transaction = Current.user.transactions.find(params[:id])
  end

  def load_dashboard_metrics
    @start_date, @end_date, @period = resolve_period_range
    @metrics = FinancialAggregationService.call(
      user: Current.user,
      start_date: @start_date,
      end_date: @end_date
    )
    filtered_transactions = resolve_transaction_filters(@metrics.transactions)
    @pagination = Pagination.new(filtered_transactions, page: params[:page], per_page: 25)
  end

  def transaction_params
    params.require(:transaction).permit(:title, :amount, :transaction_type, :payment_method, :occurred_at)
  end
end
