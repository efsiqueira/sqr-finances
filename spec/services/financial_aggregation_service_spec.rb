# frozen_string_literal: true

require "rails_helper"

RSpec.describe FinancialAggregationService do
  let(:user) { create(:user) }
  let(:start_date) { Date.new(2026, 10, 1) }
  let(:end_date) { Date.new(2026, 10, 31) }

  describe ".call" do
    subject(:result) { described_class.call(user: user, start_date: start_date, end_date: end_date) }

    context "quando não há transações no período nem no histórico" do
      it "retorna 0.0 BigDecimal para todos os campos monetários e indicadores zerados" do
        expect(result.total_income).to eq(BigDecimal("0.0"))
        expect(result.total_expense).to eq(BigDecimal("0.0"))
        expect(result.period_result).to eq(BigDecimal("0.0"))
        expect(result.opening_balance).to eq(BigDecimal("0.0"))
        expect(result.accumulated_balance).to eq(BigDecimal("0.0"))
        expect(result.income_count).to eq(0)
        expect(result.expense_count).to eq(0)
        expect(result.income_variation_pct).to be_nil
        expect(result.expense_variation_pct).to be_nil
        expect(result.active_recurrences_count).to eq(0)
        expect(result.balance_variation_pct).to eq(0.0)
        expect(result.commitment_percentage).to eq(0.0)
        expect(result.balance_sparkline.size).to eq(31)
        expect(result.balance_sparkline).to all(eq(0.0))
        expect(result.balance_sparkline).to be_frozen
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

      it "calcula receitas, despesas, resultado, comprometimento e variação com precisão" do
        expect(result.total_income).to eq(BigDecimal("5250.75"))
        expect(result.total_expense).to eq(BigDecimal("1300.00"))
        expect(result.period_result).to eq(BigDecimal("3950.75"))
        expect(result.opening_balance).to eq(BigDecimal("0.0"))
        expect(result.accumulated_balance).to eq(BigDecimal("3950.75"))
        expect(result.income_count).to eq(2)
        expect(result.expense_count).to eq(2)
        expect(result.income_variation_pct).to eq(100.0)
        expect(result.expense_variation_pct).to eq(100.0)
        expect(result.balance_variation_pct).to eq(100.0)
        expect(result.commitment_percentage).to eq(24.8)
      end

      it "deriva balance_sparkline acumulada por dia terminando no saldo acumulado" do
        expect(result.balance_sparkline.size).to eq(31)
        expect(result.balance_sparkline[0]).to eq(0.0)
        expect(result.balance_sparkline[4]).to eq(5000.0)
        expect(result.balance_sparkline[9]).to eq(3799.5)
        expect(result.balance_sparkline[19]).to eq(4050.25)
        expect(result.balance_sparkline[24]).to eq(3950.75)
        expect(result.balance_sparkline.last).to eq(3950.75)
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

      it "inclui transações anteriores no opening_balance e saldo acumulado, mas exclui dos totais do período" do
        expect(result.total_income).to eq(BigDecimal("300.00"))
        expect(result.total_expense).to eq(BigDecimal("50.00"))
        expect(result.period_result).to eq(BigDecimal("250.00"))
        expect(result.opening_balance).to eq(BigDecimal("800.00"))
        # Saldo anterior (1000 - 200 = 800) + resultado do período (300 - 50 = 250) = 1050.00
        expect(result.accumulated_balance).to eq(BigDecimal("1050.00"))
        expect(result.balance_variation_pct).to eq(31.3)
        expect(result.commitment_percentage).to eq(16.7)
        expect(result.balance_sparkline.first).to eq(1100.0)
        expect(result.balance_sparkline.last).to eq(1050.0)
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

    context "com casos de borda para variação do saldo e comprometimento" do
      it "retorna -100.0 na variação e 100.0 no comprometimento quando há apenas despesas sem histórico anterior" do
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 10, 12, 0, 0))

        expect(result.opening_balance).to eq(BigDecimal("0.0"))
        expect(result.accumulated_balance).to eq(BigDecimal("-400.00"))
        expect(result.balance_variation_pct).to eq(-100.0)
        expect(result.commitment_percentage).to eq(100.0)
      end

      it "mantém sinal positivo na variação quando o saldo inicial é negativo e há recuperação no período" do
        create(:transaction, :expense, user: user, amount: BigDecimal("1000.00"), payment_method: "boleto", occurred_at: Time.zone.local(2026, 9, 10, 12, 0, 0))
        create(:transaction, :income, user: user, amount: BigDecimal("500.00"), occurred_at: Time.zone.local(2026, 10, 10, 12, 0, 0))

        expect(result.opening_balance).to eq(BigDecimal("-1000.00"))
        expect(result.accumulated_balance).to eq(BigDecimal("-500.00"))
        expect(result.balance_variation_pct).to eq(50.0)
      end

      it "mantém sinal negativo na variação quando o saldo inicial é negativo e piora no período" do
        create(:transaction, :expense, user: user, amount: BigDecimal("1000.00"), payment_method: "boleto", occurred_at: Time.zone.local(2026, 9, 10, 12, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("250.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 10, 12, 0, 0))

        expect(result.opening_balance).to eq(BigDecimal("-1000.00"))
        expect(result.accumulated_balance).to eq(BigDecimal("-1250.00"))
        expect(result.balance_variation_pct).to eq(-25.0)
      end

      it "calcula comprometimento acima de 100% quando despesas superam receitas" do
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Time.zone.local(2026, 10, 5, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("1250.00"), payment_method: "debit", occurred_at: Time.zone.local(2026, 10, 8, 10, 0, 0))

        expect(result.commitment_percentage).to eq(125.0)
      end
    end

    context "com período de um único dia (period=day)" do
      let(:start_date) { Date.new(2026, 10, 15) }
      let(:end_date) { Date.new(2026, 10, 15) }

      before do
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Time.zone.local(2026, 10, 10, 10, 0, 0))
        create(:transaction, :income, user: user, amount: BigDecimal("250.00"), occurred_at: Time.zone.local(2026, 10, 15, 14, 0, 0))
      end

      it "retorna sparkline com dois pontos [opening_balance, accumulated_balance]" do
        expect(result.balance_sparkline).to eq([ 1000.0, 1250.0 ])
        expect(result.balance_variation_pct).to eq(25.0)
      end
    end

    context "com período longo (> 62 dias, granularidade mensal)" do
      let(:start_date) { Date.new(2026, 1, 1) }
      let(:end_date) { Date.new(2026, 4, 30) }

      before do
        create(:transaction, :income, user: user, amount: BigDecimal("500.00"), occurred_at: Time.zone.local(2025, 12, 20, 10, 0, 0))
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Time.zone.local(2026, 1, 15, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 1, 20, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("600.00"), payment_method: "debit", occurred_at: Time.zone.local(2026, 3, 10, 10, 0, 0))
      end

      it "reutiliza os buckets mensais do cash_flow_chart para montar balance_sparkline sem N+1" do
        expect(result.cash_flow_chart.granularity).to eq(:month)
        expect(result.opening_balance).to eq(BigDecimal("500.00"))
        expect(result.balance_sparkline).to eq([ 1100.0, 1100.0, 500.0, 500.0 ])
        expect(result.accumulated_balance).to eq(BigDecimal("500.00"))
        expect(result.balance_variation_pct).to eq(0.0)
      end
    end

    context "sem queries N+1 na agregação SQL" do
      before do
        5.times do |i|
          create(:transaction, :income, user: user, amount: BigDecimal("100.00"), occurred_at: Time.zone.local(2026, 10, i + 1, 10, 0, 0))
          create(:transaction, :expense, user: user, amount: BigDecimal("40.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, i + 1, 12, 0, 0))
        end
      end

      it "executa número constante de queries SQL (sem N+1 por bucket ou registro)" do
        sql_queries = []
        callback = ->(_name, _start, _finish, _id, payload) do
          next if payload[:name] == "SCHEMA" || payload[:cached]

          sql_queries << payload[:sql] if payload[:sql].start_with?("SELECT")
        end

        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          described_class.call(user: user, start_date: start_date, end_date: end_date)
        end

        expect(sql_queries.size).to eq(5)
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

      it "não vaza dados do outro usuário nos totais, saldo inicial, sparkline nem no saldo acumulado" do
        expect(result.total_income).to eq(BigDecimal("1500.00"))
        expect(result.total_expense).to eq(BigDecimal("300.00"))
        expect(result.period_result).to eq(BigDecimal("1200.00"))
        expect(result.opening_balance).to eq(BigDecimal("0.0"))
        expect(result.accumulated_balance).to eq(BigDecimal("1200.00"))
        expect(result.balance_sparkline.last).to eq(1200.0)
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
        expect(result.opening_balance).to be_a(BigDecimal)
        expect(result.accumulated_balance).to be_a(BigDecimal)
      end

      it "impede mutação de atributos por ser imutável" do
        expect { result.total_income = BigDecimal("100.00") }.to raise_error(NoMethodError)
      end
    end

    context "com variação percentual de entradas e saídas vs. período anterior de mesma duração" do
      let(:other_user) { create(:user) }
      let(:start_date) { Date.new(2026, 10, 6) }
      let(:end_date) { Date.new(2026, 10, 10) } # 5 dias (período anterior: 01/10 a 05/10)

      before do
        # Antes do período anterior (30/09 — não entra na base comparativa)
        create(:transaction, :income, user: user, amount: BigDecimal("9999.00"), occurred_at: Date.new(2026, 9, 30).end_of_day)
        create(:transaction, :expense, user: user, amount: BigDecimal("9999.00"), payment_method: "pix", occurred_at: Date.new(2026, 9, 30).end_of_day)

        # Período anterior exato (01/10 00:00 até 05/10 23:59:59.999999)
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Date.new(2026, 10, 1).beginning_of_day)
        create(:transaction, :expense, user: user, amount: BigDecimal("500.00"), payment_method: "pix", occurred_at: Date.new(2026, 10, 5).end_of_day)

        # Outro usuário no período anterior (isolamento multi-tenant)
        create(:transaction, :income, user: other_user, amount: BigDecimal("50000.00"), occurred_at: Date.new(2026, 10, 2).noon)
        create(:transaction, :expense, user: other_user, amount: BigDecimal("50000.00"), payment_method: "debit", occurred_at: Date.new(2026, 10, 2).noon)

        # Período atual (06/10 a 10/10)
        create(:transaction, :income, user: user, amount: BigDecimal("1250.00"), occurred_at: Date.new(2026, 10, 6).beginning_of_day)
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "boleto", occurred_at: Date.new(2026, 10, 10).end_of_day)
      end

      it "calcula income_variation_pct e expense_variation_pct respeitando limites exatos e isolamento de tenant" do
        expect(result.income_count).to eq(1)
        expect(result.expense_count).to eq(1)
        expect(result.income_variation_pct).to eq(25.0)
        expect(result.expense_variation_pct).to eq(-20.0)
      end

      it "retorna -100.0 quando houve movimentação no período anterior e 0 no atual" do
        next_result = described_class.call(user: user, start_date: Date.new(2026, 10, 11), end_date: Date.new(2026, 10, 15))

        expect(next_result.income_count).to eq(0)
        expect(next_result.expense_count).to eq(0)
        expect(next_result.income_variation_pct).to eq(-100.0)
        expect(next_result.expense_variation_pct).to eq(-100.0)
      end

      it "funciona para período de 1 único dia comparando com o dia imediatamente anterior" do
        day_result = described_class.call(user: user, start_date: Date.new(2026, 10, 6), end_date: Date.new(2026, 10, 6))

        expect(day_result.income_variation_pct).to eq(100.0)
        expect(day_result.expense_variation_pct).to eq(-100.0)
      end
    end

    context "com contagem de regras de recorrência ativas (active_recurrences_count)" do
      let(:other_user) { create(:user) }

      before do
        create(:recurrence, :income, user: user, active: true, deleted_at: nil)
        create(:recurrence, :expense, user: user, active: true, deleted_at: nil)
        create(:recurrence, :expense, user: user, active: false, deleted_at: nil)
        create(:recurrence, :expense, user: user, active: true, deleted_at: Time.current)
        create(:recurrence, :income, user: other_user, active: true, deleted_at: nil)
      end

      it "conta apenas recorrências ativas e não deletadas do próprio usuário" do
        expect(result.active_recurrences_count).to eq(2)
      end
    end
  end
end
