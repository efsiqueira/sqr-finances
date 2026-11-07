# frozen_string_literal: true

require "flipper"

module FeatureFlags
  module_function

  def enabled?(feature_key, actor = Current.user)
    return false if feature_key.blank?

    key = normalize_key(feature_key)
    ::Flipper.enabled?(key, actor)
  rescue StandardError => e
    Rails.logger.error("[FeatureFlags] Error checking flag #{feature_key}: #{e.message}")
    false
  end

  def enable(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.enable(key)
  end

  def disable(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.disable(key)
  end

  def enable_actor(feature_key, actor)
    key = normalize_key(feature_key)
    ::Flipper.enable_actor(key, actor)
  end

  def disable_actor(feature_key, actor)
    key = normalize_key(feature_key)
    ::Flipper.disable_actor(key, actor)
  end

  def enable_percentage_of_actors(feature_key, percentage)
    key = normalize_key(feature_key)
    pct = percentage.to_i.clamp(0, 100)
    ::Flipper.enable_percentage_of_actors(key, pct)
  end

  def disable_percentage_of_actors(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.disable_percentage_of_actors(key)
  end

  def add(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.add(key)
  end

  def remove(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.remove(key)
  end

  def exist?(feature_key)
    key = normalize_key(feature_key)
    ::Flipper.exist?(key)
  end

  def feature(feature_key)
    key = normalize_key(feature_key)
    ::Flipper[key]
  end

  def all
    ::Flipper.features.sort_by(&:name)
  end

  def actors_for(feature_or_key)
    f = feature_or_key.is_a?(::Flipper::Feature) ? feature_or_key : feature(feature_or_key)
    user_ids = f.actors_value.filter_map do |flipper_id|
      parts = flipper_id.split(";", 2)
      parts[1].to_i if parts[0] == "User" && parts[1].present?
    end

    User.where(id: user_ids).order(:name)
  end

  def normalize_key(key)
    key.to_s.strip.downcase.tr(" -", "_")
  end
end
