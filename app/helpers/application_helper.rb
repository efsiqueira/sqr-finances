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
                "bg-blue-100 dark:bg-blue-950/80 text-blue-700 dark:text-blue-300 border-blue-200 dark:border-blue-800"
    when "enterprise"
                "bg-amber-100 dark:bg-amber-950/80 text-amber-700 dark:text-amber-300 border-amber-200 dark:border-amber-800"
    else
                "bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 border-slate-200 dark:border-slate-700"
    end

    dot_class = case plan.key.to_s
    when "pro" then "bg-blue-500"
    when "enterprise" then "bg-amber-500"
    else "bg-slate-400"
    end

    size_classes = size == :xs ? "px-1.5 py-0.5 text-[9px]" : "px-2 py-0.5 text-[10px]"

    content_tag(:span, class: "inline-flex items-center gap-1 #{size_classes} rounded-full font-bold uppercase tracking-wider border #{classes}") do
      concat content_tag(:span, "", class: "w-1.5 h-1.5 rounded-full #{dot_class}")
      concat(t("plans.names.#{plan.key}", default: plan.name))
    end
  end
end
