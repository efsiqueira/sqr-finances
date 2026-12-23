# frozen_string_literal: true

module Billing
  class PlanDiff
    FeatureItem = Data.define(:key, :coming_soon) do
      def coming_soon?
        coming_soon
      end
    end

    attr_reader :user, :from_plan, :target_plan

    alias_method :current_plan, :from_plan

    def initialize(user:, target_plan:)
      @user = user
      @from_plan = user.plan
      @target_plan = target_plan
    end

    def direction
      return :same if from_plan.id == target_plan.id
      return :upgrade if target_plan.price_cents > from_plan.price_cents
      return :downgrade if target_plan.price_cents < from_plan.price_cents

      :lateral
    end

    def upgrade?
      direction == :upgrade
    end

    def downgrade?
      direction == :downgrade
    end

    def same?
      direction == :same
    end

    def lateral?
      direction == :lateral
    end

    def gained_features
      @gained_features ||= begin
        from_keys = normalized_features(from_plan)
        target_keys = normalized_features(target_plan)
        Plan::AVAILABLE_FEATURES.select { |key| target_keys.include?(key) && !from_keys.include?(key) }
      end
    end

    def lost_features
      @lost_features ||= begin
        from_keys = normalized_features(from_plan)
        target_keys = normalized_features(target_plan)
        Plan::AVAILABLE_FEATURES.select { |key| from_keys.include?(key) && !target_keys.include?(key) }
      end
    end

    def gained_feature_items
      @gained_feature_items ||= gained_features.map { |key| build_feature_item(key) }
    end

    def lost_feature_items
      @lost_feature_items ||= lost_features.map { |key| build_feature_item(key) }
    end

    def coming_soon?(feature_key)
      Plan.coming_soon_feature?(feature_key)
    end

    def clears_custom_features?
      !same? && user.custom_features_override?
    end

    def current_plan_off_grid?
      !from_plan.active?
    end

    def price_delta_cents
      target_plan.price_cents - from_plan.price_cents
    end

    private

    def normalized_features(plan)
      Array(plan.features).map(&:to_s)
    end

    def build_feature_item(key)
      FeatureItem.new(key: key, coming_soon: coming_soon?(key))
    end
  end
end
