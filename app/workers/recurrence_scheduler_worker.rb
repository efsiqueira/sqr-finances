# frozen_string_literal: true

class RecurrenceSchedulerWorker
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 3

  def perform
    RecurrenceProcessorService.call(reference_date: Date.current)
  end
end
