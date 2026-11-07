# frozen_string_literal: true

module FeatureFlagsHelper
  def feature_enabled?(feature_key, actor = Current.user)
    FeatureFlags.enabled?(feature_key, actor)
  end
end
