# frozen_string_literal: true

require "rails_helper"

RSpec.describe FinancialAggregationService do
  let(:user) { create(:user) }
  let(:start_date) { Date.new(2026, 10, 1) }
  let(:end_date) { Date.new(2026, 10, 31) }

  describe ".call" do
    subject(:result) { described_class.call(user: user, start_date: start_date, end_date: end_date) }

    context "quando não há transações no período nem no histórico" do
      it "retorna 0.0 BigDecimal para todos os campos monetários" do
        expect(result.total_income).to eq(BigDecimal("0.0"))
        expect(result.total_expense).to eq(BigDecimal("0.0"))
        expect(result.period_result).to eq(BigDecimal("0.0"))
        expect(result.accumulated_balance).to eq(BigDecimal("0.0"))
      end

      it "retorna uma relação vazia de transações" do
        expect(result.transactions).to be_empty
        expect(result.transactions).to be_a(ActiveRecord::Relation)
      end
    end

    context "com consolidação exata do período selecionado" do
      let!(:income1) do
        create(:transaction, :income, user: user, amount: BigDecimal("5000.00"), occurred_at: Time.zone.local(2026, 10, 5, 10, 0, 0))
      end
      let!(:income2) do
        create(:transaction, :income, user: user, amount: BigDecimal("250.75"), occurred_at: Time.zone.local(2026, 10, 20, 15, 30, 0))
      end
      let!(:expense1) do
        create(:transaction, :expense, user: user, amount: BigDecimal("1200.50"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 10, 12, 0, 0))
      end
      let!(:expense2) do
        create(:transaction, :expense, user: user, amount: BigDecimal("99.50"), payment_method: "debit", occurred_at: Time.zone.local(2026, 10, 25, 9, 15, 0))
      end

      it "calcula receitas, despesas e resultado com precisão BigDecimal" do
        expect(result.total_income).to eq(BigDecimal("5250.75"))
        expect(result.total_expense).to eq(BigDecimal("1300.00"))
        expect(result.period_result).to eq(BigDecimal("3950.75"))
        expect(result.accumulated_balance).to eq(BigDecimal("3950.75"))
      end

      it "retorna transações ordenadas cronologicamente em ordem decrescente (occurred_at DESC)" do
        expect(result.transactions.to_a).to eq([ expense2, income2, expense1, income1 ])
      end
    end

    context "com saldo acumulado histórico (accumulated_balance) e limites temporais" do
      # Transações anteriores ao período
      let!(:past_income) do
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Time.zone.local(2026, 9, 15, 14, 0, 0))
      end
      let!(:past_expense) do
        create(:transaction, :expense, user: user, amount: BigDecimal("200.00"), payment_method: "boleto", occurred_at: Time.zone.local(2026, 9, 20, 10, 0, 0))
      end

      # Transações no período (incluindo limites exatos de início e fim do dia)
      let!(:period_start_income) do
        create(:transaction, :income, user: user, amount: BigDecimal("300.00"), occurred_at: start_date.beginning_of_day)
      end
      let!(:period_end_expense) do
        create(:transaction, :expense, user: user, amount: BigDecimal("50.00"), payment_method: "cash", occurred_at: end_date.end_of_day)
      end

      # Transações posteriores ao período
      let!(:future_income) do
        create(:transaction, :income, user: user, amount: BigDecimal("2000.00"), occurred_at: Time.zone.local(2026, 11, 1, 0, 0, 1))
      end
      let!(:future_expense) do
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 11, 10, 8, 0, 0))
      end

      it "inclui transações anteriores no saldo acumulado, mas exclui dos totais do período" do
        expect(result.total_income).to eq(BigDecimal("300.00"))
        expect(result.total_expense).to eq(BigDecimal("50.00"))
        expect(result.period_result).to eq(BigDecimal("250.00"))
        # Saldo anterior (1000 - 200 = 800) + resultado do período (300 - 50 = 250) = 1050.00
        expect(result.accumulated_balance).to eq(BigDecimal("1050.00"))
      end

      it "ignora transações posteriores a end_date no cálculo do saldo acumulado e do período" do
        expect(result.accumulated_balance).to eq(BigDecimal("1050.00"))
        expect(result.total_income).to eq(BigDecimal("300.00"))
        expect(result.transactions).not_to include(future_income, future_expense)
      end

      it "filtra a lista de transações estritamente dentro da janela temporal [start_date, end_date]" do
        expect(result.transactions).to contain_exactly(period_start_income, period_end_expense)
      end
    end

    context "com isolamento multi-tenant (RF-002)" do
      let(:other_user) { create(:user) }

      before do
        create(:transaction, :income, user: user, amount: BigDecimal("1500.00"), occurred_at: Time.zone.local(2026, 10, 15, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("300.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 16, 11, 0, 0))

        # Transações do outro usuário no mesmo período e anteriores
        create(:transaction, :income, user: other_user, amount: BigDecimal("99999.00"), occurred_at: Time.zone.local(2026, 10, 15, 10, 0, 0))
        create(:transaction, :expense, user: other_user, amount: BigDecimal("88888.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 16, 11, 0, 0))
        create(:transaction, :income, user: other_user, amount: BigDecimal("77777.00"), occurred_at: Time.zone.local(2026, 9, 10, 10, 0, 0))
      end

      it "não vaza dados do outro usuário nos totais do período nem no saldo acumulado" do
        expect(result.total_income).to eq(BigDecimal("1500.00"))
        expect(result.total_expense).to eq(BigDecimal("300.00"))
        expect(result.period_result).to eq(BigDecimal("1200.00"))
        expect(result.accumulated_balance).to eq(BigDecimal("1200.00"))
      end

      it "retorna apenas as transações do usuário proprietário" do
        expect(result.transactions.pluck(:user_id).uniq).to eq([ user.id ])
      end
    end

    context "com imutabilidade do DTO e tipagem de dados" do
      it "retorna uma instância de FinancialAggregationService::Result congelada (immutable Data value object)" do
        expect(result).to be_a(FinancialAggregationService::Result)
        expect(result).to be_frozen
        expect(result.cash_flow_chart).to be_a(DashboardChartsService::CashFlowData)
        expect(result.payment_methods_chart).to be_a(DashboardChartsService::PaymentMethodsData)
      end

      it "garante que todos os campos monetários são instâncias de BigDecimal" do
        expect(result.total_income).to be_a(BigDecimal)
        expect(result.total_expense).to be_a(BigDecimal)
        expect(result.period_result).to be_a(BigDecimal)
        expect(result.accumulated_balance).to be_a(BigDecimal)
      end

      it "impede mutação de atributos por ser imutável" do
        expect { result.total_income = BigDecimal("100.00") }.to raise_error(NoMethodError)
      end
    end
  end
end
