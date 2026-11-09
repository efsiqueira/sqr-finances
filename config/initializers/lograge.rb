# frozen_string_literal: true

require "lograge"

Rails.application.configure do
  config.lograge.enabled = Rails.env.production? || Rails.env.staging? || ENV["LOGRAGE_ENABLED"] == "true"
  config.lograge.formatter = Lograge::Formatters::Json.new
  config.lograge.base_controller_class = [ "ActionController::Base" ]

  config.lograge.custom_options = lambda do |event|
    payload = event.payload
    custom = {
      request_id: payload[:request_id],
      user_id: payload[:user_id],
      ip: payload[:ip]
    }

    if payload[:params].is_a?(Hash)
      params = payload[:params].except("controller", "action", "format")
      custom[:params] = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter(params)
    end

    custom
  end
end
