# frozen_string_literal: true

module PeriodFilterable
  extend ActiveSupport::Concern

  MAX_CUSTOM_DAYS = 365

  private

  def resolve_period_range
    period = params[:period].presence || session[:dashboard_period] || "month"
    ref_date = parse_date(params[:date]) || parse_date(session[:dashboard_ref_date]) || Date.current

    start_date, end_date = case period
    when "day"
      [ ref_date, ref_date ]
    when "year"
      [ ref_date.beginning_of_year, ref_date.end_of_year ]
    when "custom"
      resolve_custom_range(ref_date)
    else
      period = "month"
      [ ref_date.beginning_of_month, ref_date.end_of_month ]
    end

    @ref_date = ref_date

    session[:dashboard_period] = period
    session[:dashboard_ref_date] = ref_date.iso8601
    session[:dashboard_start_date] = start_date.iso8601
    session[:dashboard_end_date] = end_date.iso8601

    [ start_date, end_date, period ]
  end

  def resolve_custom_range(fallback_date)
    custom_start = parse_date(params[:start_date]) || parse_date(session[:dashboard_start_date]) || fallback_date.beginning_of_month
    custom_end   = parse_date(params[:end_date])   || parse_date(session[:dashboard_end_date])   || fallback_date.end_of_month

    if custom_end < custom_start
      @filter_error = I18n.t("dashboard.filter_error.end_date_before_start", default: "A data final deve ser maior ou igual à data inicial.")
      return [ fallback_date.beginning_of_month, fallback_date.end_of_month ]
    end

    if (custom_end - custom_start).to_i > MAX_CUSTOM_DAYS
      @filter_error = I18n.t("dashboard.filter_error.max_days_exceeded", default: "O intervalo personalizado não pode exceder 365 dias.")
      custom_end = custom_start + MAX_CUSTOM_DAYS.days
    end

    [ custom_start, custom_end ]
  end

  def parse_date(value)
    Date.iso8601(value.to_s)
  rescue ArgumentError
    nil
  end
end
