# frozen_string_literal: true

module Admin
  class FeatureFlagsController < BaseController
    before_action :set_feature, only: %i[destroy toggle_global update_percentage add_actor remove_actor]

    def index
      features = FeatureFlags.all

      if params[:q].present?
        query = params[:q].to_s.strip.downcase
        features = features.select { |f| f.name.to_s.downcase.include?(query) }
      end

      if params[:status].present?
        case params[:status]
        when "enabled"
          features = features.select(&:on?)
        when "disabled"
          features = features.select(&:off?)
        when "conditional"
          features = features.select(&:conditional?)
        end
      end

      @features = features
      @all_features_count = FeatureFlags.all.size
      @enabled_count = FeatureFlags.all.count(&:on?)
      @conditional_count = FeatureFlags.all.count(&:conditional?)
      @disabled_count = FeatureFlags.all.count(&:off?)

      # Candidates for actor selection (limit for performance, order by name)
      @users = User.order(:name).limit(100)
    end

    def create
      raw_key = params[:key].to_s.strip
      if raw_key.blank?
        redirect_to admin_feature_flags_path, alert: t("flash.admin.feature_flags.key_required")
        return
      end

      key = FeatureFlags.normalize_key(raw_key)
      if FeatureFlags.exist?(key)
        redirect_to admin_feature_flags_path, alert: t("flash.admin.feature_flags.already_exists", key: key)
        return
      end

      FeatureFlags.add(key)
      redirect_to admin_feature_flags_path, notice: t("flash.admin.feature_flags.created", key: key)
    end

    def destroy
      FeatureFlags.remove(@feature.name)
      redirect_to admin_feature_flags_path, notice: t("flash.admin.feature_flags.deleted", key: @feature.name)
    end

    def toggle_global
      if @feature.on?
        FeatureFlags.disable(@feature.name)
        notice_key = "disabled"
      else
        FeatureFlags.enable(@feature.name)
        notice_key = "enabled"
      end

      redirect_to admin_feature_flags_path, notice: t("flash.admin.feature_flags.#{notice_key}", key: @feature.name)
    end

    def update_percentage
      percentage = params[:percentage].to_i

      if percentage.positive?
        FeatureFlags.enable_percentage_of_actors(@feature.name, percentage)
        notice = t("flash.admin.feature_flags.percentage_updated", key: @feature.name, percentage: percentage)
      else
        FeatureFlags.disable_percentage_of_actors(@feature.name)
        notice = t("flash.admin.feature_flags.percentage_cleared", key: @feature.name)
      end

      redirect_to admin_feature_flags_path, notice: notice
    end

    def add_actor
      user = User.find_by(id: params[:user_id])
      if user.blank?
        redirect_to admin_feature_flags_path, alert: t("flash.admin.feature_flags.user_not_found")
        return
      end

      FeatureFlags.enable_actor(@feature.name, user)
      redirect_to admin_feature_flags_path, notice: t("flash.admin.feature_flags.actor_added", user: user.name, key: @feature.name)
    end

    def remove_actor
      user = User.find_by(id: params[:user_id])
      if user.blank?
        redirect_to admin_feature_flags_path, alert: t("flash.admin.feature_flags.user_not_found")
        return
      end

      FeatureFlags.disable_actor(@feature.name, user)
      redirect_to admin_feature_flags_path, notice: t("flash.admin.feature_flags.actor_removed", user: user.name, key: @feature.name)
    end

    private

    def set_feature
      key = FeatureFlags.normalize_key(params[:id])
      unless FeatureFlags.exist?(key)
        redirect_to admin_feature_flags_path, alert: t("flash.admin.feature_flags.not_found")
        return
      end

      @feature = FeatureFlags.feature(key)
    end
  end
end
