# frozen_string_literal: true

require "rails_helper"

RSpec.describe DashboardHelper, type: :helper do
  describe "#prev_period_date" do
    it "moves back one day for day period" do
      expect(helper.prev_period_date("day", Date.new(2026, 3, 1))).to eq(Date.new(2026, 2, 28))
    end

    it "moves to beginning of previous month avoiding end-of-month drift" do
      expect(helper.prev_period_date("month", Date.new(2026, 3, 31))).to eq(Date.new(2026, 2, 1))
      expect(helper.prev_period_date("month", Date.new(2026, 1, 31))).to eq(Date.new(2025, 12, 1))
    end

    it "moves to beginning of previous year safely on leap days" do
      expect(helper.prev_period_date("year", Date.new(2024, 2, 29))).to eq(Date.new(2023, 1, 1))
    end
  end

  describe "#next_period_date" do
    it "moves forward one day for day period" do
      expect(helper.next_period_date("day", Date.new(2026, 2, 28))).to eq(Date.new(2026, 3, 1))
    end

    it "moves to beginning of next month avoiding end-of-month drift" do
      expect(helper.next_period_date("month", Date.new(2026, 1, 31))).to eq(Date.new(2026, 2, 1))
      expect(helper.next_period_date("month", Date.new(2026, 12, 15))).to eq(Date.new(2027, 1, 1))
    end

    it "moves to beginning of next year safely on leap days" do
      expect(helper.next_period_date("year", Date.new(2024, 2, 29))).to eq(Date.new(2025, 1, 1))
    end
  end

  describe "#period_display_label" do
    let(:ref_date) { Date.new(2026, 5, 15) }

    it "formats day, month, year and custom labels in pt-BR" do
      I18n.with_locale(:"pt-BR") do
        expect(helper.period_display_label("day", ref_date)).to eq("15 de Maio de 2026")
        expect(helper.period_display_label("month", ref_date)).to eq("Maio de 2026")
        expect(helper.period_display_label("year", ref_date)).to eq("2026")
        expect(
          helper.period_display_label("custom", start_date: Date.new(2026, 5, 1), end_date: Date.new(2026, 5, 20))
        ).to eq("01/05/2026 até 20/05/2026")
      end
    end

    it "formats day, month, year and custom labels in en" do
      I18n.with_locale(:en) do
        expect(helper.period_display_label("day", ref_date)).to eq("May 15, 2026")
        expect(helper.period_display_label("month", ref_date)).to eq("May 2026")
        expect(helper.period_display_label("year", ref_date)).to eq("2026")
        expect(
          helper.period_display_label("custom", start_date: Date.new(2026, 5, 1), end_date: Date.new(2026, 5, 20))
        ).to eq("05/01/2026 to 05/20/2026")
      end
    end
  end

  describe "#current_period?" do
    it "checks whether ref_date falls in the current day, month, or year" do
      travel_to Date.new(2026, 5, 15) do
        expect(helper.current_period?("day", Date.new(2026, 5, 15))).to be(true)
        expect(helper.current_period?("day", Date.new(2026, 5, 14))).to be(false)

        expect(helper.current_period?("month", Date.new(2026, 5, 1))).to be(true)
        expect(helper.current_period?("month", Date.new(2026, 4, 30))).to be(false)

        expect(helper.current_period?("year", Date.new(2026, 1, 1))).to be(true)
        expect(helper.current_period?("year", Date.new(2025, 12, 31))).to be(false)

        expect(helper.current_period?("custom", Date.new(2026, 5, 15))).to be(false)
      end
    end
  end

  describe "#active_secondary_filters_count" do
    it "returns 0 when all filters are at defaults" do
      expect(
        helper.active_secondary_filters_count(
          transaction_type: "all",
          payment_method: "all",
          sort: "date_desc",
          group_by: "none"
        )
      ).to eq(0)
    end

    it "counts each active non-default secondary filter" do
      expect(
        helper.active_secondary_filters_count(
          transaction_type: "expense",
          payment_method: "pix",
          sort: "amount_desc",
          group_by: "day"
        )
      ).to eq(4)
    end
  end

  describe "#balance_sparkline_path" do
    it "returns an empty string when values are empty" do
      expect(helper.balance_sparkline_path([])).to eq("")
    end

    it "draws a horizontal line for a single value or flat series" do
      expect(helper.balance_sparkline_path([ 100 ])).to eq("M 3.0,19.0 L 137.0,19.0")
      expect(helper.balance_sparkline_path([ 50, 50, 50 ])).to eq("M 3.0,19.0 L 70.0,19.0 L 137.0,19.0")
    end

    it "maps ascending values from bottom to top" do
      path = helper.balance_sparkline_path([ 0, 50, 100 ], width: 100, height: 40, padding: 0)
      expect(path).to eq("M 0.0,40.0 L 50.0,20.0 L 100.0,0.0")
    end
  end

  describe "#format_variation_badge" do
    it "formats positive, negative and zero variations with explicit signs" do
      I18n.with_locale(:"pt-BR") do
        expect(helper.format_variation_badge(12.34)).to eq("+12,3%")
        expect(helper.format_variation_badge(-5.6)).to eq("-5,6%")
        expect(helper.format_variation_badge(0)).to eq("0,0%")
      end

      I18n.with_locale(:en) do
        expect(helper.format_variation_badge(12.34)).to eq("+12.3%")
        expect(helper.format_variation_badge(-5.6)).to eq("-5.6%")
        expect(helper.format_variation_badge(0)).to eq("0.0%")
      end

      expect(helper.format_variation_badge(nil)).to be_nil
    end
  end

  describe "#format_donut_percentage" do
    it "shows < 0.1% for positive amounts that round below 0.1%" do
      I18n.with_locale(:"pt-BR") do
        expect(helper.format_donut_percentage(0.0, 0.01)).to eq("< 0,1%")
        expect(helper.format_donut_percentage(25.4, 100.0)).to eq("25,4%")
        expect(helper.format_donut_percentage(0.0, 0.0)).to eq("0,0%")
      end

      I18n.with_locale(:en) do
        expect(helper.format_donut_percentage(0.0, 0.01)).to eq("< 0.1%")
        expect(helper.format_donut_percentage(25.4, 100.0)).to eq("25.4%")
      end
    end
  end
end
