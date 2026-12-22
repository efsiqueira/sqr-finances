# frozen_string_literal: true

require "rails_helper"

RSpec.describe UiHelper, type: :helper do
  describe "#ui_card_classes" do
    it "returns canonical card classes and appends extra classes" do
      expect(helper.ui_card_classes("p-4")).to include("bg-surface-card", "rounded-[20px]", "border", "p-4")
    end
  end

  describe "#ui_button_classes" do
    it "returns styled classes for primary, secondary, ghost and danger variants" do
      expect(helper.ui_button_classes(variant: :primary, size: :sm)).to include("bg-brand-primary", "h-9", "rounded-full")
      expect(helper.ui_button_classes(variant: :secondary)).to include("border-border-default")
      expect(helper.ui_button_classes(variant: :ghost)).to include("hover:bg-surface-subtle")
      expect(helper.ui_button_classes(variant: :danger)).to include("text-negative-fg")
    end
  end

  describe "#ui_input_classes" do
    it "uses 16px mobile floor (text-base md:text-sm) to prevent iOS Safari auto-zoom" do
      expect(helper.ui_input_classes).to include("text-base md:text-sm")
    end
  end
end
