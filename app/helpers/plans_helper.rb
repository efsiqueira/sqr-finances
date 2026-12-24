# frozen_string_literal: true

module PlansHelper
  def plan_display_name(plan)
    return "" if plan.nil?

    t("plans.names.#{plan.key}", default: plan.name)
  end

  def plan_display_description(plan)
    return "" if plan.nil?

    t("plans.descriptions.#{plan.key}", default: plan.description.to_s)
  end

  def plan_formatted_price(plan)
    return "" if plan.nil?
    return t("plans.price.free_label") if plan.price_cents.to_i.zero?

    number_to_currency(plan.price)
  end

  def plan_feature_label(feature_key)
    t("plans.features.#{feature_key}", default: feature_key.to_s.humanize)
  end

  def plan_feature_description(feature_key)
    t("plans.features.#{feature_key}_desc", default: "")
  end

  def plan_previous_plan_reference(plan, all_plans)
    idx = all_plans.index { |item| item.id == plan.id }
    return nil if idx.nil? || idx.zero?

    all_plans[idx - 1]
  end

  def plan_unique_features(plan, all_plans)
    prev_plan = plan_previous_plan_reference(plan, all_plans)
    return Plan::BASE_FEATURES if prev_plan.nil?

    prev_keys = Array(prev_plan.features).map(&:to_s)
    plan.ordered_features.reject { |key| prev_keys.include?(key) }
  end

  def plan_feature_included?(plan, feature_key)
    return true if Plan::BASE_FEATURES.include?(feature_key.to_s)

    plan.has_feature?(feature_key)
  end

  def plan_active_since_date(subscription, user)
    timestamp = subscription&.current_period_starts_at || user&.created_at
    return "—" if timestamp.nil?

    l(timestamp.to_date, format: :default)
  end

  def plan_log_actor_label(log, viewer:)
    if log.self_service_source?
      t("plans.history.source_self")
    elsif log.admin_source?
      t("plans.history.source_admin")
    elsif log.source == "system"
      t("plans.history.source_system")
    elsif log.changed_by_id == viewer&.id
      t("plans.history.source_self")
    else
      t("plans.history.source_admin")
    end
  end

  def plan_card_cta_label(plan, current_plan)
    return t("plans.cards.current_button") if plan.id == current_plan.id

    plan_name = plan_display_name(plan)
    if plan.price_cents > current_plan.price_cents
      t("plans.cards.upgrade_to", plan: plan_name)
    else
      t("plans.cards.change_to", plan: plan_name)
    end
  end
end
