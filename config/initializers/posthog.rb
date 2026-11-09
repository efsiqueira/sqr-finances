# frozen_string_literal: true

require "posthog-ruby"

if ENV["POSTHOG_API_KEY"].present? && (Rails.env.production? || Rails.env.staging? || ENV["POSTHOG_ENABLED"] == "true")
  PostHogClient = PostHog::Client.new(
    api_key: ENV["POSTHOG_API_KEY"],
    host: ENV.fetch("POSTHOG_HOST", "https://us.i.posthog.com"),
    on_error: proc { |status, msg| Rails.logger.warn("[PostHog] Error #{status}: #{msg}") }
  )
else
  PostHogClient = nil
end
