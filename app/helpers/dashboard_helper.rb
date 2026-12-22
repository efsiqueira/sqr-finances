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

  def balance_sparkline_path(values, width: 140, height: 38, padding: 3)
    points = Array(values).map(&:to_f)
    return "" if points.empty?

    if points.size == 1
      y = (height / 2.0).round(1)
      return "M #{padding.to_f.round(1)},#{y} L #{(width - padding).to_f.round(1)},#{y}"
    end

    min_val = points.min
    max_val = points.max
    range = max_val - min_val
    usable_width = width - (padding * 2)
    usable_height = height - (padding * 2)
    step_x = usable_width.to_f / (points.size - 1)

    coords = points.each_with_index.map do |val, idx|
      x = (padding + (idx * step_x)).round(1)
      y = if range.zero?
            (height / 2.0).round(1)
      else
            (height - padding - (((val - min_val) / range) * usable_height)).round(1)
      end
      "#{idx.zero? ? 'M' : 'L'} #{x},#{y}"
    end

    coords.join(" ")
  end

  def format_variation_badge(percentage)
    return nil if percentage.nil?

    pct = percentage.to_f
    sign = if pct.positive?
             "+"
    elsif pct.negative?
             "-"
    else
             ""
    end
    formatted = number_with_precision(pct.abs, precision: 1)
    "#{sign}#{formatted}%"
  end

  def format_donut_percentage(percentage, amount = nil)
    pct = percentage.to_f
    if amount.present? && amount.to_f.positive? && pct < 0.1
      separator = I18n.t("number.format.separator", default: ".")
      return "< 0#{separator}1%"
    end

    "#{number_with_precision(pct, precision: 1)}%"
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
