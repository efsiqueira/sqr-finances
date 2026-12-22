# frozen_string_literal: true

module DashboardHelper
  def prev_period_date(period, ref_date)
    date = normalize_period_date(ref_date)

    case period.to_s
    when "day"
      date - 1.day
    when "year"
      date.prev_year.beginning_of_year
    else
      date.prev_month.beginning_of_month
    end
  end

  def next_period_date(period, ref_date)
    date = normalize_period_date(ref_date)

    case period.to_s
    when "day"
      date + 1.day
    when "year"
      date.next_year.beginning_of_year
    else
      date.next_month.beginning_of_month
    end
  end

  def period_display_label(period, ref_date = nil, start_date: nil, end_date: nil)
    case period.to_s
    when "day"
      I18n.l(normalize_period_date(ref_date || start_date), format: :long)
    when "year"
      normalize_period_date(ref_date || start_date).year.to_s
    when "custom"
      range_start = normalize_period_date(start_date || ref_date)
      range_end = normalize_period_date(end_date || range_start)
      "#{I18n.l(range_start)} #{I18n.t('dashboard.date_interval.to')} #{I18n.l(range_end)}"
    else
      I18n.l(normalize_period_date(ref_date || start_date), format: :month_year).capitalize
    end
  end

  def current_period?(period, ref_date)
    date = normalize_period_date(ref_date)
    today = Date.current

    case period.to_s
    when "day"
      date == today
    when "year"
      date.year == today.year
    when "custom"
      false
    else
      date.year == today.year && date.month == today.month
    end
  end

  def active_secondary_filters_count(transaction_type: nil, payment_method: nil, sort: nil, group_by: nil)
    count = 0
    count += 1 if transaction_type.present? && transaction_type != "all"
    count += 1 if payment_method.present? && payment_method != "all"
    count += 1 if sort.present? && sort != "date_desc"
    count += 1 if group_by.present? && group_by != "none"
    count
  end

  private

  def normalize_period_date(value)
    return Date.current if value.nil?
    return value.to_date if value.respond_to?(:to_date)

    Date.iso8601(value.to_s)
  rescue ArgumentError
    Date.current
  end
end
