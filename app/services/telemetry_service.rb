# frozen_string_literal: true

class TelemetryService
  SENSITIVE_KEYS = %i[
    password password_confirmation password_digest token secret auth_token
    email amount title description cpf document
  ].freeze

  class << self
    attr_writer :client

    def client
      @client || (defined?(PostHogClient) ? PostHogClient : nil)
    end

    def enabled?
      client.present?
    end

    def identify(user)
      return unless enabled? && user.present?

      distinct_id = user.id.to_s
      properties = {
        created_at: user.created_at&.iso8601,
        locale: I18n.locale.to_s
      }
      properties[:admin] = user.admin? if user.respond_to?(:admin?)
      properties[:plan] = user.plan&.name if user.respond_to?(:plan) && user.plan

      client.identify(distinct_id: distinct_id, properties: properties)
    rescue StandardError => e
      Rails.logger.warn("[TelemetryService] identify failed: #{e.message}")
      nil
    end

    def capture(event_name, properties = {}, user: nil)
      return unless enabled?

      distinct_id = resolve_distinct_id(user)
      sanitized_properties = sanitize_properties(properties)

      client.capture(
        distinct_id: distinct_id,
        event: event_name.to_s,
        properties: sanitized_properties
      )
    rescue StandardError => e
      Rails.logger.warn("[TelemetryService] capture failed for event '#{event_name}': #{e.message}")
      nil
    end

    private

    def resolve_distinct_id(user)
      user&.id&.to_s || (defined?(Current) && Current.user&.id&.to_s) || "anonymous"
    end

    def sanitize_properties(properties)
      return {} unless properties.is_a?(Hash)

      properties.each_with_object({}) do |(key, value), hash|
        sym_key = key.to_sym
        next if SENSITIVE_KEYS.include?(sym_key)

        hash[sym_key] = value.is_a?(Time) || value.is_a?(Date) ? value.iso8601 : value
      end
    end
  end
end
