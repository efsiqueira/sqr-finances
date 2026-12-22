# frozen_string_literal: true

module UiHelper
  def ui_card_classes(extra = nil)
    [
      "bg-white dark:bg-slate-900 rounded-xl border border-slate-200/80 dark:border-slate-800 shadow-2xs",
      extra
    ].compact.join(" ")
  end

  def ui_button_classes(variant: :primary, size: :md, extra: nil)
    base = "inline-flex items-center justify-center gap-1.5 font-semibold rounded-lg transition-all cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-500"

    variant_classes = case variant.to_sym
    when :secondary
      "bg-white dark:bg-slate-800 text-slate-700 dark:text-slate-200 border border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-700/80 shadow-2xs"
    when :ghost
      "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100 hover:bg-slate-100 dark:hover:bg-slate-800"
    when :danger
      "bg-white dark:bg-slate-800 text-rose-700 dark:text-rose-400 border border-rose-200 dark:border-rose-900/60 hover:bg-rose-50 dark:hover:bg-rose-950/50 shadow-2xs"
    else
      "bg-blue-600 hover:bg-blue-700 active:bg-blue-800 text-white shadow-xs"
    end

    size_classes = case size.to_sym
    when :sm
      "h-9 px-3 text-xs"
    when :lg
      "h-11 px-5 text-sm"
    else
      "h-11 sm:h-10 px-4 text-sm"
    end

    [ base, variant_classes, size_classes, extra ].compact.join(" ")
  end

  def ui_input_classes(extra = nil)
    [
      "w-full h-11 sm:h-10 px-3 text-base md:text-sm bg-white dark:bg-slate-800 border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-slate-100 rounded-lg shadow-2xs placeholder-slate-500 dark:placeholder-slate-400 focus:outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/20 transition-all",
      extra
    ].compact.join(" ")
  end
end
