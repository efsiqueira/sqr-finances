# frozen_string_literal: true

class RecurrenceExecutionService
  def self.call(recurrence:, target_date:)
    new(recurrence, target_date).call
  end

  def initialize(recurrence, target_date)
    @recurrence = recurrence
    @target_date = target_date.is_a?(String) ? Date.iso8601(target_date) : target_date.to_date
  end

  def call
    return nil if @recurrence.deleted? || !@recurrence.active?

    transaction = nil

    ActiveRecord::Base.transaction do
      transaction = @recurrence.user.transactions.create!(
        title: @recurrence.title,
        amount: @recurrence.amount,
        transaction_type: @recurrence.transaction_type,
        payment_method: @recurrence.payment_method,
        occurred_at: @target_date.in_time_zone.middle_of_day
      )

      RecurrenceExecution.create!(
        recurrence: @recurrence,
        financial_transaction: transaction,
        scheduled_for: @target_date
      )
    end

    transaction
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => e
    raise unless duplicate_execution_error?(e)

    Rails.logger.info("Recurrence ##{@recurrence.id} for #{@target_date} already executed.")
    nil
  end

  private

  def duplicate_execution_error?(error)
    return true if error.is_a?(ActiveRecord::RecordNotUnique)

    error.is_a?(ActiveRecord::RecordInvalid) &&
      error.record.is_a?(RecurrenceExecution) &&
      error.record.errors.of_kind?(:scheduled_for, :taken)
  end
end
