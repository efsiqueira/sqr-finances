# frozen_string_literal: true

# Linhas da janela de ajuda (TS-005). Lista só os atalhos já entregues: cada
# história preenche a sua âncora. A ordem das âncoras é a ordem na tela.
module ShortcutsHelper
  SHORTCUT_GROUPS = %i[anywhere dashboard recurrences].freeze

  ShortcutRow = Data.define(:group, :label, :keys, :joiner, :single_key)

  def shortcut_groups
    rows = shortcut_rows.group_by(&:group)
    SHORTCUT_GROUPS.filter_map { |group| [ group, rows[group] ] if rows[group] }
  end

  private

  def shortcut_rows
    [
      # US-01
      shortcut_row(:anywhere, "open_help", "?", single_key: true),
      shortcut_row(:anywhere, "close", "Esc"),

      # US-05

      # US-06
      shortcut_row(:dashboard, "search_title", "/", single_key: true),

      # US-02
      shortcut_row(:dashboard, "range", "Shift", t("shortcuts.keys.click"), joiner: :plus),
      shortcut_row(:dashboard, "range_keyboard", "Shift", t("shortcuts.keys.space"), joiner: :plus),

      # US-03
      shortcut_row(:dashboard, "clear_selection", "Esc"),

      # US-04
      shortcut_row(:dashboard, "rename", "Tab", "Enter", joiner: :then),
      shortcut_row(:recurrences, "rename", "Tab", "Enter", joiner: :then)
    ]
  end

  # joiner: :plus (teclas juntas) ou :then (uma depois da outra)
  def shortcut_row(group, label, *keys, joiner: nil, single_key: false)
    ShortcutRow.new(group:, label: t("shortcuts.rows.#{label}"), keys:, joiner:, single_key:)
  end
end
