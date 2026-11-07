# frozen_string_literal: true

require "flipper"
require "flipper/adapters/active_record"

Rails.application.configure do
  config.flipper.strict = false
end

# Make feature_enabled? available globally across the application (controllers, views, services, jobs)
module Kernel
  def feature_enabled?(feature_key, actor = Current.user)
    FeatureFlags.enabled?(feature_key, actor)
  end
end
