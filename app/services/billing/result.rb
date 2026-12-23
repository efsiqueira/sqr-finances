# frozen_string_literal: true

module Billing
  Result = Data.define(
    :status,
    :subscription,
    :plan_change_log,
    :error_code,
    :error_message,
    :checkout_url
  ) do
    def self.ok(subscription:, plan_change_log: nil, checkout_url: nil)
      new(
        status: :ok,
        subscription: subscription,
        plan_change_log: plan_change_log,
        error_code: nil,
        error_message: nil,
        checkout_url: checkout_url
      )
    end

    def self.noop(subscription:, error_code: nil, error_message: nil)
      new(
        status: :noop,
        subscription: subscription,
        plan_change_log: nil,
        error_code: error_code,
        error_message: error_message,
        checkout_url: nil
      )
    end

    def self.conflict(error_code: :plan_changed_concurrently, error_message: nil, subscription: nil)
      new(
        status: :conflict,
        subscription: subscription,
        plan_change_log: nil,
        error_code: error_code,
        error_message: error_message,
        checkout_url: nil
      )
    end

    def self.invalid(error_code:, error_message: nil, subscription: nil)
      new(
        status: :invalid,
        subscription: subscription,
        plan_change_log: nil,
        error_code: error_code,
        error_message: error_message,
        checkout_url: nil
      )
    end

    def ok?
      status == :ok
    end

    def noop?
      status == :noop
    end

    def conflict?
      status == :conflict
    end

    def invalid?
      status == :invalid
    end
  end
end
