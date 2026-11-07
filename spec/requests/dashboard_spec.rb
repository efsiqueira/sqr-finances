# frozen_string_literal: true

require "rails_helper"

RSpec.describe "DashboardController", type: :request do
  let(:user) { create(:user, name: "Ada Lovelace", email: "ada@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Authentication requirement" do
    it "redirects unauthenticated user to /login when accessing root_path" do
      get root_path
      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Faça login para continuar.")
    end

    it "redirects unauthenticated user to /login when accessing dashboard_path" do
      get dashboard_path
      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Faça login para continuar.")
    end
  end

  describe "Authenticated dashboard rendering" do
    before do
      sign_in(user)
    end

    it "renders HTTP 200 with the 3 canonical Turbo Frames and table body" do
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
      expect(response.body).to include('<turbo-frame id="dashboard_charts">')
      expect(response.body).to include('<turbo-frame id="transaction_form_container">')
      expect(response.body).to include('<turbo-frame id="transactions_list">')
      expect(response.body).to include('id="transactions_table_body"')
      expect(response.body).to include('id="transactions_count"')
      expect(response.body).to include("Personalizado")
      expect(response.body).not_to include(">Custom<")
      expect(response.body).to include('data-controller="theme"')
      expect(response.body).to include('data-action="click->theme#toggle"')
      expect(response.body).to include("sqr_theme")
      expect(response.body).to include('<meta name="turbo-prefetch" content="false">')
    end

    it "displays consolidated metrics cards and transactions for current month by default" do
      # Historical transaction (prior month)
      create(
        :transaction,
        :income,
        user: user,
        title: "Salário Anterior",
        amount: BigDecimal("3000.00"),
        occurred_at: 1.month.ago.middle_of_day
      )

      # Current month income
      create(
        :transaction,
        :income,
        user: user,
        title: "Salário Atual",
        amount: BigDecimal("5000.00"),
        occurred_at: Time.current.beginning_of_month + 2.days
      )

      # Current month expense
      create(
        :transaction,
        :expense,
        user: user,
        title: "Supermercado",
        amount: BigDecimal("1200.00"),
        payment_method: "pix",
        occurred_at: Time.current.beginning_of_month + 5.days
      )

      get dashboard_path

      expect(response).to have_http_status(:ok)

      # Total Entradas do período: R$ 5.000,00
      expect(response.body).to include("R$ 5.000,00")
      # Total Saídas do período: R$ 1.200,00
      expect(response.body).to include("R$ 1.200,00")
      # Resultado do período: 5000 - 1200 = R$ 3.800,00
      expect(response.body).to include("R$ 3.800,00")
      # Saldo Acumulado: 3000 + 5000 - 1200 = R$ 6.800,00
      expect(response.body).to include("R$ 6.800,00")

      # Current month transactions visible in list
      expect(response.body).to include("Salário Atual")
      expect(response.body).to include("Supermercado")
      # Prior month transaction not in list
      expect(response.body).not_to include("Salário Anterior")
    end
  end

  describe "Temporal navigation and period filtering" do
    let(:ref_date) { Date.new(2026, 5, 15) }

    before do
      sign_in(user)

      # Transaction on 2026-05-15
      create(
        :transaction,
        :income,
        user: user,
        title: "Venda Diária",
        amount: BigDecimal("450.00"),
        occurred_at: Time.zone.parse("2026-05-15 10:00:00")
      )

      # Transaction on 2026-05-20 (same month, different day)
      create(
        :transaction,
        :expense,
        user: user,
        title: "Aluguel Maio",
        amount: BigDecimal("1500.00"),
        payment_method: "boleto",
        occurred_at: Time.zone.parse("2026-05-20 14:00:00")
      )

      # Transaction on 2026-08-10 (same year, different month)
      create(
        :transaction,
        :income,
        user: user,
        title: "Bônus Agosto",
        amount: BigDecimal("2000.00"),
        occurred_at: Time.zone.parse("2026-08-10 09:00:00")
      )

      # Transaction on 2025-12-01 (different year)
      create(
        :transaction,
        :income,
        user: user,
        title: "Renda 2025",
        amount: BigDecimal("1000.00"),
        occurred_at: Time.zone.parse("2025-12-01 12:00:00")
      )
    end

    it "filters transactions accurately for period=day" do
      get dashboard_path, params: { period: "day", date: "2026-05-15" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Venda Diária")
      expect(response.body).not_to include("Aluguel Maio")
      expect(response.body).not_to include("Bônus Agosto")
      expect(response.body).not_to include("Renda 2025")

      # Day total income: 450.00, expense: 0.00
      expect(response.body).to include("R$ 450,00")
      expect(response.body).to include("R$ 0,00")
    end

    it "filters transactions accurately for period=month" do
      get dashboard_path, params: { period: "month", date: "2026-05-15" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Venda Diária")
      expect(response.body).to include("Aluguel Maio")
      expect(response.body).not_to include("Bônus Agosto")
      expect(response.body).not_to include("Renda 2025")

      # Month income: 450.00, expense: 1500.00
      expect(response.body).to include("R$ 450,00")
      expect(response.body).to include("R$ 1.500,00")
      expect(response.body).to include("-R$ 1.050,00")
    end

    it "filters transactions accurately for period=year" do
      get dashboard_path, params: { period: "year", date: "2026-05-15" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Venda Diária")
      expect(response.body).to include("Aluguel Maio")
      expect(response.body).to include("Bônus Agosto")
      expect(response.body).not_to include("Renda 2025")

      # Year income: 450 + 2000 = 2450.00, expense: 1500.00, result: 950.00
      expect(response.body).to include("R$ 2.450,00")
      expect(response.body).to include("R$ 1.500,00")
      expect(response.body).to include("R$ 950,00")
    end

    it "filters transactions accurately for period=custom within valid range" do
      get dashboard_path, params: { period: "custom", start_date: "2026-05-01", end_date: "2026-05-18" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Venda Diária")
      expect(response.body).not_to include("Aluguel Maio")
      expect(response.body).not_to include("Bônus Agosto")
    end

    it "persists active period selection in session" do
      get dashboard_path, params: { period: "year", date: "2026-05-15" }
      expect(session[:dashboard_period]).to eq("year")

      # Subsequent request without period param retains session
      get dashboard_path
      expect(response.body).to include("Bônus Agosto")
    end
  end

  describe "Custom period 365-day boundary and validation rules" do
    before do
      sign_in(user)
    end

    it "caps interval to 365 days and renders warning message when range exceeds 365 days" do
      get dashboard_path, params: {
        period: "custom",
        start_date: "2025-01-01",
        end_date: "2026-06-01"
      }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("O intervalo personalizado não pode exceder 365 dias.")

      # Verify that start and end dates stored in session were clamped to 365 days
      start_d = Date.iso8601(session[:dashboard_start_date])
      end_d = Date.iso8601(session[:dashboard_end_date])
      expect((end_d - start_d).to_i).to eq(365)
    end

    it "falls back to month and renders warning message when end_date is before start_date" do
      get dashboard_path, params: {
        period: "custom",
        start_date: "2026-05-20",
        end_date: "2026-05-10"
      }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("A data final deve ser maior ou igual à data inicial.")

      # Falls back to beginning and end of current month
      start_d = Date.iso8601(session[:dashboard_start_date])
      end_d = Date.iso8601(session[:dashboard_end_date])
      expect(start_d).to eq(Date.current.beginning_of_month)
      expect(end_d).to eq(Date.current.end_of_month)
    end
  end

  describe "Multi-tenant isolation (RF-002)" do
    let(:other_user) { create(:user, name: "Charles Babbage", email: "charles@example.com") }

    before do
      sign_in(user)

      # User's transaction
      create(
        :transaction,
        :income,
        user: user,
        title: "Ada Salário",
        amount: BigDecimal("4000.00"),
        occurred_at: Time.current
      )

      # Other user's transaction
      create(
        :transaction,
        :income,
        user: other_user,
        title: "Charles Consultoria",
        amount: BigDecimal("99000.00"),
        occurred_at: Time.current
      )
    end

    it "does not display other tenants' transactions or include them in consolidated metrics" do
      get dashboard_path

      expect(response).to have_http_status(:ok)

      # User's own data is present
      expect(response.body).to include("Ada Salário")
      expect(response.body).to include("R$ 4.000,00")

      # Other tenant's data is strictly absent
      expect(response.body).not_to include("Charles Consultoria")
      expect(response.body).not_to include("99.000,00")
      expect(response.body).not_to include("R$ 99.000,00")
    end
  end

  describe "Dashboard charts rendering" do
    before do
      sign_in(user)
    end

    context "when there are transactions in the period" do
      before do
        create(
          :transaction,
          :income,
          user: user,
          title: "Salário",
          amount: BigDecimal("3500.00"),
          occurred_at: Time.current
        )
        create(
          :transaction,
          :expense,
          user: user,
          title: "Mercado",
          amount: BigDecimal("500.00"),
          payment_method: "pix",
          occurred_at: Time.current
        )
      end

      it "renders the dashboard_charts frame and chart cards with data-controller='chart'" do
        get dashboard_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="dashboard_charts">')
        expect(response.body).to include('data-testid="card-cash-flow-chart"')
        expect(response.body).to include('data-testid="card-payment-methods-chart"')
        expect(response.body).to include('data-controller="chart"')
        expect(response.body).to include('data-chart-type-value="bar"')
        expect(response.body).to include('data-chart-type-value="doughnut"')
        expect(response.body).to include("Fluxo de Caixa")
        expect(response.body).to include("Despesas por Forma de Pagamento")
      end

      it "renders chart titles and payment labels in English when locale is en" do
        get dashboard_path, params: { locale: "en" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Cash Flow")
        expect(response.body).to include("Expenses by Payment Method")
        expect(response.body).to include("Pix")
      end
    end

    context "when there are no transactions in the period" do
      it "renders empty states for both charts" do
        get dashboard_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="dashboard_charts">')
        expect(response.body).to include("Nenhuma movimentação registrada no período selecionado.")
        expect(response.body).to include("Nenhuma despesa registrada no período selecionado.")
      end
    end
  end
end
