# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceSummaryService, type: :service do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }

  describe ".call" do
    subject(:result) { described_class.call(user: user) }

    context "when user has no recurrences" do
      it "returns a frozen zeroed Result" do
        expect(result).to be_a(described_class::Result)
        expect(result).to be_frozen
        expect(result.total_count).to eq(0)
        expect(result.active_count).to eq(0)
        expect(result.monthly_income).to eq(BigDecimal("0.0"))
        expect(result.monthly_expense).to eq(BigDecimal("0.0"))
        expect(result.has_non_monthly).to be(false)
      end
    end

    context "when user is nil" do
      it "returns a zeroed Result safely" do
        nil_result = described_class.call(user: nil)

        expect(nil_result.total_count).to eq(0)
        expect(nil_result.active_count).to eq(0)
        expect(nil_result.monthly_income).to eq(BigDecimal("0.0"))
        expect(nil_result.monthly_expense).to eq(BigDecimal("0.0"))
        expect(nil_result.has_non_monthly).to be(false)
      end
    end

    context "with only active monthly recurrences" do
      before do
        create(:recurrence, :income, user: user, frequency: "monthly", amount: BigDecimal("5000.00"), active: true)
        create(:recurrence, :expense, user: user, frequency: "monthly", amount: BigDecimal("2200.50"), active: true)
        create(:recurrence, :expense, user: user, frequency: "monthly", amount: BigDecimal("300.25"), active: true)
      end

      it "sums monthly amounts directly and marks has_non_monthly as false" do
        expect(result.total_count).to eq(3)
        expect(result.active_count).to eq(3)
        expect(result.monthly_income).to eq(BigDecimal("5000.00"))
        expect(result.monthly_expense).to eq(BigDecimal("2500.75"))
        expect(result.has_non_monthly).to be(false)
      end
    end

    context "with weekly, monthly, and yearly recurrences plus paused and soft-deleted rules" do
      before do
        # Active incomes:
        # monthly: 3000.00
        # weekly: 120.00 * 52 / 12 = 520.00
        # yearly: 1200.00 / 12 = 100.00
        # => total monthly_income = 3620.00
        create(:recurrence, :income, user: user, frequency: "monthly", amount: BigDecimal("3000.00"), active: true)
        create(:recurrence, :income, user: user, frequency: "weekly", amount: BigDecimal("120.00"), active: true)
        create(:recurrence, :income, user: user, frequency: "yearly", amount: BigDecimal("1200.00"), active: true)

        # Active expenses:
        # monthly: 1000.00
        # weekly: 100.00 * 52 / 12 = 433.3333...
        # yearly: 1000.00 / 12 = 83.3333...
        # => total monthly_expense = 1516.6666... => 1516.67
        create(:recurrence, :expense, user: user, frequency: "monthly", amount: BigDecimal("1000.00"), active: true)
        create(:recurrence, :expense, user: user, frequency: "weekly", amount: BigDecimal("100.00"), active: true)
        create(:recurrence, :expense, user: user, frequency: "yearly", amount: BigDecimal("1000.00"), active: true)

        # Paused rules (count toward total_count, excluded from active_count and monthly sums)
        create(:recurrence, :income, user: user, frequency: "monthly", amount: BigDecimal("9999.00"), active: false)
        create(:recurrence, :expense, user: user, frequency: "weekly", amount: BigDecimal("500.00"), active: false)

        # Soft-deleted rules (completely excluded from total_count, active_count, and sums)
        create(:recurrence, :expense, user: user, frequency: "monthly", amount: BigDecimal("8888.00"), active: false, deleted_at: 1.day.ago)
        create(:recurrence, :income, user: user, frequency: "yearly", amount: BigDecimal("7777.00"), active: true, deleted_at: 1.hour.ago)

        # Other user's active rules (multi-tenant isolation ADR-008)
        create(:recurrence, :income, user: other_user, frequency: "monthly", amount: BigDecimal("50000.00"), active: true)
        create(:recurrence, :expense, user: other_user, frequency: "weekly", amount: BigDecimal("1000.00"), active: true)
      end

      it "normalizes frequencies with BigDecimal precision, excludes paused/deleted/other-tenant sums, and sets has_non_monthly" do
        expect(result.total_count).to eq(8)
        expect(result.active_count).to eq(6)
        expect(result.monthly_income).to eq(BigDecimal("3620.00"))
        expect(result.monthly_expense).to eq(BigDecimal("1516.67"))
        expect(result.has_non_monthly).to be(true)
      end

      it "executes strictly 1 SQL query without N+1" do
        sql_queries = []
        callback = ->(_name, _start, _finish, _id, payload) do
          next if payload[:name] == "SCHEMA" || payload[:cached]

          sql_queries << payload[:sql] if payload[:sql].start_with?("SELECT")
        end

        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          described_class.call(user: user)
        end

        expect(sql_queries.size).to eq(1)
      end
    end

    context "when the only non-monthly recurrence is paused" do
      before do
        create(:recurrence, :expense, user: user, frequency: "monthly", amount: BigDecimal("500.00"), active: true)
        create(:recurrence, :expense, user: user, frequency: "yearly", amount: BigDecimal("1200.00"), active: false)
      end

      it "sets has_non_monthly to false" do
        expect(result.total_count).to eq(2)
        expect(result.active_count).to eq(1)
        expect(result.monthly_expense).to eq(BigDecimal("500.00"))
        expect(result.has_non_monthly).to be(false)
      end
    end
  end
end
