# frozen_string_literal: true

module ApplicationHelper
  def format_currency(amount)
    number_to_currency(amount.to_d)
  end

  def can_use_feature?(feature_key)
    Current.user&.can_use_feature?(feature_key) || false
  end

  def plan_badge(plan, size: :sm)
    return if plan.nil?

    classes = case plan.key.to_s
    when "pro"
                "bg-brand-soft-bg text-brand-soft-fg border-brand-primary/25"
    when "enterprise"
                "bg-warning-bg text-warning-fg border-warning-fg/25"
    else
                "bg-surface-subtle text-fg-secondary border-border-default"
    end

    dot_class = case plan.key.to_s
    when "pro" then "bg-brand-primary"
    when "enterprise" then "bg-warning-fg"
    else "bg-fg-muted"
    end

    size_classes = size == :xs ? "px-2 py-0.5 text-xs" : "px-2.5 py-0.5 text-xs"

    content_tag(:span, class: "inline-flex items-center gap-1 #{size_classes} rounded-full font-bold uppercase tracking-wider border #{classes}") do
      concat content_tag(:span, "", class: "w-1.5 h-1.5 rounded-full #{dot_class}", aria: { hidden: true })
      concat(t("plans.names.#{plan.key}", default: plan.name))
    end
  end
end
