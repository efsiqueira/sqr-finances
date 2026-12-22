# frozen_string_literal: true

module UiHelper
  def ui_card_classes(extra = nil)
    [
      "bg-surface-card rounded-[20px] border border-border-default shadow-[var(--shadow-card)]",
      extra
    ].compact.join(" ")
  end

  def ui_button_classes(variant: :primary, size: :md, extra: nil)
    base = "inline-flex items-center justify-center gap-1.5 font-semibold rounded-full transition-all cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-brand-primary focus-visible:ring-offset-2 focus-visible:ring-offset-surface-card"

    variant_classes = case variant.to_sym
    when :secondary
      "bg-surface-card text-fg-primary border border-border-default hover:bg-surface-subtle hover:border-border-strong"
    when :ghost
      "text-fg-secondary hover:text-fg-primary hover:bg-surface-subtle"
    when :danger
      "bg-surface-card text-negative-fg border border-negative-fg/30 hover:bg-negative-bg"
    else
      "bg-brand-primary hover:bg-brand-primary-hover text-white dark:text-[#090E17]"
    end

    size_classes = case size.to_sym
    when :sm
      "h-9 px-3.5 text-xs"
    when :lg
      "h-11 px-5 text-sm"
    else
      "h-11 sm:h-10 px-4 text-sm"
    end

    [ base, variant_classes, size_classes, extra ].compact.join(" ")
  end

  def ui_input_classes(extra = nil)
    [
      "w-full h-11 md:h-10 px-3 text-base md:text-sm bg-surface-card border border-border-default text-fg-primary rounded-xl placeholder:text-fg-muted focus:outline-none focus:border-brand-primary focus:ring-2 focus:ring-brand-primary/20 transition-all",
      extra
    ].compact.join(" ")
  end
end
