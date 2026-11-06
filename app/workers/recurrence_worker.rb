# frozen_string_literal: true

class RecurrenceWorker
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 5

  def perform(recurrence_id, target_date_iso)
    recurrence = Recurrence.find_by(id: recurrence_id)
    return unless recurrence

    RecurrenceExecutionService.call(
      recurrence: recurrence,
      target_date: Date.iso8601(target_date_iso)
    )
  end
end
