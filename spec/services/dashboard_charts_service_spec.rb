# frozen_string_literal: true

require "rails_helper"

RSpec.describe DashboardChartsService do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:start_date) { Date.new(2026, 10, 1) }
  let(:end_date) { Date.new(2026, 10, 5) }

  describe ".call" do
    subject(:result) { described_class.call(user: user, start_date: start_date, end_date: end_date) }

    context "quando não há transações no período" do
      it "retorna cash_flow com labels para cada dia e dados zerados (has_data: false)" do
        cash_flow = result.cash_flow

        expect(cash_flow.has_data).to be(false)
        expect(cash_flow.granularity).to eq(:day)
        expect(cash_flow.labels).to eq(%w[01/10 02/10 03/10 04/10 05/10])
        expect(cash_flow.income_data).to eq([ 0.0, 0.0, 0.0, 0.0, 0.0 ])
        expect(cash_flow.expense_data).to eq([ 0.0, 0.0, 0.0, 0.0, 0.0 ])
      end

      it "retorna payment_methods vazio (has_data: false)" do
        payment_methods = result.payment_methods

        expect(payment_methods.has_data).to be(false)
        expect(payment_methods.total).to eq(0.0)
        expect(payment_methods.keys).to be_empty
        expect(payment_methods.labels).to be_empty
        expect(payment_methods.amounts).to be_empty
        expect(payment_methods.percentages).to be_empty
        expect(payment_methods.colors).to be_empty
        expect(payment_methods.color_tokens).to be_empty
      end
    end

    context "com transações diárias no período (granularity: :day)" do
      before do
        create(:transaction, :income, user: user, amount: BigDecimal("1500.00"), occurred_at: Time.zone.local(2026, 10, 1, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("200.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 1, 14, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("300.00"), payment_method: "boleto", occurred_at: Time.zone.local(2026, 10, 3, 11, 0, 0))
        create(:transaction, :income, user: user, amount: BigDecimal("500.00"), occurred_at: Time.zone.local(2026, 10, 5, 9, 0, 0))

        # Transação de outro usuário (não deve impactar)
        create(:transaction, :income, user: other_user, amount: BigDecimal("9999.00"), occurred_at: Time.zone.local(2026, 10, 1, 10, 0, 0))
        create(:transaction, :expense, user: other_user, amount: BigDecimal("8888.00"), payment_method: "cash", occurred_at: Time.zone.local(2026, 10, 2, 10, 0, 0))
      end

      it "agrega receitas e despesas por dia com preenchimento de dias vazios" do
        cash_flow = result.cash_flow

        expect(cash_flow.has_data).to be(true)
        expect(cash_flow.granularity).to eq(:day)
        expect(cash_flow.labels).to eq(%w[01/10 02/10 03/10 04/10 05/10])
        expect(cash_flow.income_data).to eq([ 1500.0, 0.0, 0.0, 0.0, 500.0 ])
        expect(cash_flow.expense_data).to eq([ 200.0, 0.0, 300.0, 0.0, 0.0 ])
      end

      it "calcula despesas por forma de pagamento com paleta harmônica e tokens estáveis" do
        payment_methods = result.payment_methods

        expect(payment_methods.has_data).to be(true)
        expect(payment_methods.total).to eq(500.0)
        expect(payment_methods.keys).to eq(%w[pix boleto])
        expect(payment_methods.amounts).to eq([ 200.0, 300.0 ])
        expect(payment_methods.percentages).to eq([ 40.0, 60.0 ])
        expect(payment_methods.colors).to eq([ "#164EC4", "#C93434" ])
        expect(payment_methods.color_tokens).to eq([ "--chart-donut-1", "--chart-donut-3" ])
      end
    end

    context "com todas as formas de pagamento presentes" do
      before do
        create(:transaction, :expense, user: user, amount: BigDecimal("100.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 10, 1, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("200.00"), payment_method: "debit", occurred_at: Time.zone.local(2026, 10, 2, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("300.00"), payment_method: "boleto", occurred_at: Time.zone.local(2026, 10, 3, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "cash", occurred_at: Time.zone.local(2026, 10, 4, 10, 0, 0))
      end

      it "expõe chaves, cores harmônicas da marca e color_tokens em ordem canônica" do
        payment_methods = result.payment_methods

        expect(payment_methods.keys).to eq(%w[pix debit boleto cash])
        expect(payment_methods.colors).to eq([ "#164EC4", "#0D7A48", "#C93434", "#B45309" ])
        expect(payment_methods.color_tokens).to eq(%w[--chart-donut-1 --chart-donut-2 --chart-donut-3 --chart-donut-4])
        expect(payment_methods.percentages).to eq([ 10.0, 20.0, 30.0, 40.0 ])
      end
    end

    context "com período longo (> 62 dias) ativando visão mensal (granularity: :month)" do
      let(:start_date) { Date.new(2026, 1, 1) }
      let(:end_date) { Date.new(2026, 4, 30) }

      before do
        create(:transaction, :income, user: user, amount: BigDecimal("1000.00"), occurred_at: Time.zone.local(2026, 1, 15, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("400.00"), payment_method: "pix", occurred_at: Time.zone.local(2026, 1, 20, 10, 0, 0))
        create(:transaction, :expense, user: user, amount: BigDecimal("600.00"), payment_method: "debit", occurred_at: Time.zone.local(2026, 3, 10, 10, 0, 0))
      end

      it "agrega temporalmente por mês com labels abreviados" do
        cash_flow = result.cash_flow

        expect(cash_flow.granularity).to eq(:month)
        expect(cash_flow.has_data).to be(true)
        expect(cash_flow.labels).to eq(%w[Jan/26 Fev/26 Mar/26 Abr/26])
        expect(cash_flow.income_data).to eq([ 1000.0, 0.0, 0.0, 0.0 ])
        expect(cash_flow.expense_data).to eq([ 400.0, 0.0, 600.0, 0.0 ])
      end
    end

    context "com apenas receitas no período e nenhuma despesa" do
      before do
        create(:transaction, :income, user: user, amount: BigDecimal("2500.00"), occurred_at: Time.zone.local(2026, 10, 2, 10, 0, 0))
      end

      it "tem cash_flow.has_data = true mas payment_methods.has_data = false" do
        expect(result.cash_flow.has_data).to be(true)
        expect(result.payment_methods.has_data).to be(false)
        expect(result.payment_methods.total).to eq(0.0)
      end
    end

    context "com suporte a internacionalização (en)" do
      before do
        create(:transaction, :expense, user: user, amount: BigDecimal("100.00"), payment_method: "debit", occurred_at: Time.zone.local(2026, 10, 2, 10, 0, 0))
      end

      it "traduz os nomes das formas de pagamento conforme o I18n.locale" do
        I18n.with_locale(:en) do
          en_result = described_class.call(user: user, start_date: start_date, end_date: end_date)
          expect(en_result.payment_methods.labels).to eq([ "Debit Card" ])
        end

        I18n.with_locale(:"pt-BR") do
          pt_result = described_class.call(user: user, start_date: start_date, end_date: end_date)
          expect(pt_result.payment_methods.labels).to eq([ "Cartão de Débito" ])
        end
      end
    end
  end
end
