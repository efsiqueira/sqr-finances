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
            streams = [ turbo_stream.replace(dom_id(@transaction), partial: "transactions/row", locals: { transaction: @transaction.reload }) ]
            streams << turbo_stream.prepend("flash_messages", partial: "shared/ui/flash_toast", locals: { type: :alert, message: I18n.t("shortcuts.title_save_error") }) if params[:transaction].key?(:title)
            render turbo_stream: streams, status: :unprocessable_content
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

  def bulk_destroy
    @bulk_result = Transactions::BulkActionService.destroy(
      user: Current.user,
      transaction_ids: params[:transaction_ids]
    )

    if @bulk_result.success?
      TelemetryService.capture("transactions_bulk_deleted", { count: @bulk_result.affected_count })
      load_dashboard_metrics
      @pagination_query_params = bulk_context_params.except("page")
      @bulk_notice = I18n.t("flash.transactions.bulk_destroyed", count: @bulk_result.affected_count)

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to dashboard_path(bulk_context_params), status: :see_other, notice: @bulk_notice }
      end
    else
      render_bulk_error(@bulk_result.error_key)
    end
  end

  def bulk_update
    @bulk_result = Transactions::BulkActionService.update(
      user: Current.user,
      transaction_ids: params[:transaction_ids],
      attributes: bulk_update_attributes
    )

    if @bulk_result.success?
      TelemetryService.capture(
        "transactions_bulk_updated",
        {
          count: @bulk_result.affected_count,
          updated_fields: @bulk_result.metadata[:updated_fields]
        }
      )
      load_dashboard_metrics
      @pagination_query_params = bulk_context_params.except("page")
      @bulk_notice = build_bulk_update_notice(@bulk_result)

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to dashboard_path(bulk_context_params), status: :see_other, notice: @bulk_notice }
      end
    else
      render_bulk_error(@bulk_result.error_key)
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
    if @pagination.page > @pagination.total_pages
      @pagination = Pagination.new(filtered_transactions, page: @pagination.total_pages, per_page: 25)
    end
  end

  def build_bulk_update_notice(bulk_result)
    base_notice = I18n.t("flash.transactions.bulk_updated", count: bulk_result.affected_count)
    skipped_income_count = bulk_result.metadata[:skipped_income_count].to_i
    return base_notice unless skipped_income_count.positive?

    skipped_notice = I18n.t("flash.transactions.bulk_updated_skipped_incomes", count: skipped_income_count)
    "#{base_notice} #{skipped_notice}"
  end

  def render_bulk_error(error_key)
    error_message = I18n.t("flash.transactions.bulk_errors.#{error_key}")

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.prepend(
          "flash_messages",
          partial: "shared/ui/flash_toast",
          locals: { type: :alert, message: error_message }
        ), status: :unprocessable_content
      end
      format.html do
        load_dashboard_metrics
        flash.now[:alert] = error_message
        render "dashboard/index", status: :unprocessable_content
      end
    end
  end

  def bulk_update_attributes
    if params[:bulk].is_a?(ActionController::Parameters)
      params[:bulk].permit(:transaction_type, :payment_method).to_h
    else
      {
        transaction_type: params[:bulk_transaction_type],
        payment_method: params[:bulk_payment_method]
      }.compact
    end
  end

  def bulk_context_params
    context = params.permit(
      :period, :date, :start_date, :end_date,
      :query, :transaction_type, :payment_method, :sort, :group_by, :page
    ).to_h.compact_blank
    if @pagination
      @pagination.page > 1 ? context["page"] = @pagination.page.to_s : context.delete("page")
    end
    context
  end

  def transaction_params
    params.require(:transaction).permit(:title, :amount, :transaction_type, :payment_method, :occurred_at)
  end
end
