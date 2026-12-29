# frozen_string_literal: true

class RecurrencesController < ApplicationController
  before_action :set_recurrence, only: %i[edit update destroy toggle_active]

  def index
    @recurrences_scope = Current.user.recurrences.not_deleted.order(created_at: :desc)
    @pagination = Pagination.new(@recurrences_scope, page: params[:page], per_page: 25)
    @recurrences = @pagination.records
    @summary = RecurrenceSummaryService.call(user: Current.user)
    @recurrence = Current.user.recurrences.new(
      start_date: Date.current,
      transaction_type: "expense",
      frequency: "monthly"
    )
  end

  def new
    @recurrence = Current.user.recurrences.new(
      start_date: Date.current,
      transaction_type: "expense",
      frequency: "monthly"
    )
  end

  def create
    @recurrence = Current.user.recurrences.new(recurrence_params)

    if @recurrence.save
      TelemetryService.capture(
        "recurrence_created",
        {
          frequency: @recurrence.frequency,
          transaction_type: @recurrence.transaction_type
        }
      )
      @summary = RecurrenceSummaryService.call(user: Current.user)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to recurrences_path, notice: I18n.t("flash.recurrences.created", default: "Regra de recorrência criada.") }
      end
    else
      @recurrences_scope = Current.user.recurrences.not_deleted.order(created_at: :desc)
      @pagination = Pagination.new(@recurrences_scope, page: params[:page], per_page: 25)
      @recurrences = @pagination.records
      @summary = RecurrenceSummaryService.call(user: Current.user)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("recurrence_form_container", partial: "recurrences/form", locals: { recurrence: @recurrence }), status: :unprocessable_content
        end
        format.html { render :index, status: :unprocessable_content }
      end
    end
  end

  def edit; end

  def update
    if @recurrence.update(recurrence_params)
      @summary = RecurrenceSummaryService.call(user: Current.user)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to recurrences_path, notice: I18n.t("flash.recurrences.updated", default: "Regra de recorrência atualizada.") }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          if params[:inline]
            streams = [ turbo_stream.replace(dom_id(@recurrence), partial: "recurrences/recurrence", locals: { recurrence: @recurrence.reload }) ]
            streams << turbo_stream.prepend("flash_messages", partial: "shared/ui/flash_toast", locals: { type: :alert, message: I18n.t("shortcuts.title_save_error") }) if params[:recurrence].key?(:title)
            render turbo_stream: streams, status: :unprocessable_content
          else
            render turbo_stream: turbo_stream.update("recurrence_form_container", partial: "recurrences/form", locals: { recurrence: @recurrence }), status: :unprocessable_content
          end
        end
        format.html { render :edit, status: :unprocessable_content }
      end
    end
  end

  def toggle_active
    new_active = !@recurrence.active?
    @recurrence.update!(active: new_active)
    event_name = new_active ? "recurrence_resumed" : "recurrence_paused"
    TelemetryService.capture(
      event_name,
      {
        frequency: @recurrence.frequency,
        transaction_type: @recurrence.transaction_type
      }
    )
    @summary = RecurrenceSummaryService.call(user: Current.user)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to recurrences_path, notice: I18n.t("flash.recurrences.status_updated", default: "Status da recorrência atualizado.") }
    end
  end

  def destroy
    frequency = @recurrence.frequency
    transaction_type = @recurrence.transaction_type
    @recurrence.soft_delete!
    TelemetryService.capture(
      "recurrence_cancelled",
      {
        frequency: frequency,
        transaction_type: transaction_type
      }
    )
    @summary = RecurrenceSummaryService.call(user: Current.user)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to recurrences_path, status: :see_other, notice: I18n.t("flash.recurrences.destroyed", default: "Regra de recorrência removida.") }
    end
  end

  private

  def set_recurrence
    @recurrence = Current.user.recurrences.not_deleted.find(params[:id])
  end

  def recurrence_params
    params.require(:recurrence).permit(
      :title,
      :amount,
      :transaction_type,
      :payment_method,
      :frequency,
      :start_date,
      :end_date,
      :active
    )
  end
end
