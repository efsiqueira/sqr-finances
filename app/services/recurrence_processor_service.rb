# frozen_string_literal: true

class RecurrenceProcessorService
  def self.call(reference_date: Date.current)
    new(reference_date).call
  end

  def initialize(reference_date)
    @reference_date = reference_date.is_a?(String) ? Date.iso8601(reference_date) : reference_date.to_date
  end

  def call
    Recurrence.active.find_each do |recurrence|
      due_dates_for(recurrence).each do |target_date|
        RecurrenceWorker.perform_async(recurrence.id, target_date.iso8601)
      end

      if recurrence.end_date.present? && recurrence.end_date < @reference_date
        recurrence.update!(active: false)
      end
    end
  end

  private

  def due_dates_for(recurrence)
    return [] if recurrence.start_date > @reference_date

    executed_dates = recurrence.recurrence_executions.pluck(:scheduled_for).to_set
    limit_date = [ recurrence.end_date, @reference_date ].compact.min

    dates = []
    step = 0
    loop do
      candidate = advance_date(recurrence.start_date, recurrence.frequency, step)
      break if candidate > limit_date

      dates << candidate unless executed_dates.include?(candidate)
      step += 1
    end
    dates
  end

  def advance_date(start_date, frequency, step)
    case frequency
    when "weekly"  then start_date + step.weeks
    when "monthly" then start_date + step.months
    when "yearly"  then start_date + step.years
    end
  end
end
