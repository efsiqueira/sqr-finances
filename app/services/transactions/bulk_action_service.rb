# frozen_string_literal: true

module Transactions
  class BulkActionService
    ALLOWED_UPDATE_ATTRIBUTES = %i[transaction_type payment_method].freeze

    Result = Data.define(:success, :affected_count, :error_key, :action, :metadata) do
      def success?
        success
      end
    end

    def self.destroy(user:, transaction_ids:)
      new(user: user, transaction_ids: transaction_ids).destroy
    end

    def self.update(user:, transaction_ids:, attributes:)
      new(user: user, transaction_ids: transaction_ids).update(attributes)
    end

    def initialize(user:, transaction_ids:)
      @user = user
      @transaction_ids = sanitize_ids(transaction_ids)
    end

    def destroy
      return failure(:destroy, :empty_selection) if @transaction_ids.empty?

      deleted_count = 0

      ActiveRecord::Base.transaction do
        target_ids = scoped_transactions.pluck(:id)
        next if target_ids.empty?

        RecurrenceExecution.where(transaction_id: target_ids).update_all(transaction_id: nil)
        deleted_count = scoped_transactions.where(id: target_ids).delete_all
      end

      return failure(:destroy, :not_found_or_empty) if deleted_count.zero?

      success(:destroy, deleted_count)
    end

    def update(raw_attributes)
      return failure(:update, :empty_selection) if @transaction_ids.empty?

      attrs = normalize_attributes(raw_attributes)
      return failure(:update, :invalid_attributes) if attrs.empty?
      return failure(:update, :invalid_attributes) unless valid_attribute_values?(attrs)

      if attrs[:transaction_type] == "expense" && attrs[:payment_method].blank?
        return failure(:update, :payment_method_required)
      end

      affected_count = 0
      updated_fields = []
      skipped_income_count = 0
      error_key = nil

      ActiveRecord::Base.transaction do
        target_ids = scoped_transactions.pluck(:id)
        if target_ids.empty?
          error_key = :not_found_or_empty
          next
        end

        affected_count, updated_fields, skipped_income_count, error_key = apply_bulk_update(target_ids, attrs)
      end

      return failure(:update, error_key) if error_key.present?

      success(
        :update,
        affected_count,
        updated_fields: updated_fields,
        skipped_income_count: skipped_income_count
      )
    end

    private

    def apply_bulk_update(target_ids, attrs)
      case attrs[:transaction_type]
      when "income"
        count = scoped_transactions.where(id: target_ids).update_all(
          transaction_type: "income",
          payment_method: nil,
          updated_at: Time.current
        )
        [ count, %w[transaction_type payment_method], 0, nil ]
      when "expense"
        count = scoped_transactions.where(id: target_ids).update_all(
          transaction_type: "expense",
          payment_method: attrs[:payment_method],
          updated_at: Time.current
        )
        [ count, %w[transaction_type payment_method], 0, nil ]
      else
        expense_scope = scoped_transactions.where(id: target_ids, transaction_type: "expense")
        count = expense_scope.update_all(
          payment_method: attrs[:payment_method],
          updated_at: Time.current
        )
        return [ 0, [], 0, :no_eligible_expenses ] if count.zero?

        skipped_income_count = [ target_ids.size - count, 0 ].max
        [ count, %w[payment_method], skipped_income_count, nil ]
      end
    end

    def scoped_transactions
      return Transaction.none unless @user

      @user.transactions.where(id: @transaction_ids)
    end

    def sanitize_ids(raw_ids)
      Array(raw_ids).filter_map do |raw_id|
        str = raw_id.to_s.strip
        next unless str.match?(/\A\d+\z/)

        int_id = str.to_i
        int_id if int_id.positive?
      end.uniq
    end

    def normalize_attributes(raw_attributes)
      return {} unless raw_attributes.respond_to?(:to_h)

      raw_attributes.to_h
        .symbolize_keys
        .slice(*ALLOWED_UPDATE_ATTRIBUTES)
        .transform_values { |value| value.to_s.strip.presence }
        .compact
    end

    def valid_attribute_values?(attrs)
      if attrs.key?(:transaction_type) && !Transaction::TRANSACTION_TYPES.include?(attrs[:transaction_type])
        return false
      end

      if attrs.key?(:payment_method) && !Transaction::PAYMENT_METHODS.include?(attrs[:payment_method])
        return false
      end

      true
    end

    def success(action, affected_count, metadata = {})
      Result.new(
        success: true,
        affected_count: affected_count,
        error_key: nil,
        action: action,
        metadata: metadata.freeze
      )
    end

    def failure(action, error_key)
      Result.new(
        success: false,
        affected_count: 0,
        error_key: error_key,
        action: action,
        metadata: {}.freeze
      )
    end
  end
end
