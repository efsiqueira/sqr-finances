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
      expect(response.body).to include('id="transaction_form_container"')
      expect(response.body).to match(/<turbo-frame [^>]*id="transactions_list"/)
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

    describe "stable toolbar layout" do
      def page_for(params)
        get dashboard_path, params: params
        Nokogiri::HTML(response.body)
      end

      it "keeps the Today slot in the current period, invisible and out of the tab order" do
        slot = page_for(period: "month", date: Date.current.iso8601).at_css("[data-today-slot]")

        expect(slot.at_css("a")).to be_nil
        expect(slot.at_css("span.invisible[aria-hidden='true']").text).to eq("Hoje")
      end

      it "renders Today as a link outside the current period" do
        slot = page_for(period: "month", date: "2026-05-15").at_css("[data-today-slot]")

        expect(slot.at_css("a").text).to eq("Hoje")
        expect(slot.at_css(".invisible")).to be_nil
      end

      it "stacks the subtitle inside the fixed-width title column from 90rem up" do
        subtitle = page_for(period: "custom", start_date: "2026-09-01", end_date: "2026-09-28").at_css("h1 + p")

        expect(subtitle["class"]).to include("min-[90rem]:flex-col")
        expect(subtitle.at_css("[aria-hidden='true']")["class"]).to include("min-[90rem]:hidden")
      end

      it "offers select-all both in the table header and, from md up, in the card layout" do
        page = page_for(period: "month", date: Date.current.iso8601)
        controls = page.css("input[data-bulk-selection-target='selectAll']")

        expect(controls.size).to eq(2)
        expect(controls.first.ancestors("[role='row']").first["class"]).to include("hidden md:flex")
        expect(controls.first.ancestors("[role='rowgroup']").first["class"]).to include("@min-[57rem]:hidden")
      end

      it "uses the same box classes for menu, navigator and Today slot in every period" do
        boxes = %w[day month year custom].map do |period|
          page = page_for(period: period, date: "2026-05-15", start_date: "2026-05-01", end_date: "2026-05-18")
          slot = page.at_css("[data-today-slot]")
          navigator = slot.previous_element
          width_classes = navigator["class"].split.grep(/\A(sm:)?(flex-1|flex-none|w-)/)

          [ page.at_css("[role='tablist']")["class"], width_classes, slot["class"] ]
        end

        expect(boxes.uniq.size).to eq(1)
      end
    end

    it "filters transactions accurately for period=day and captures dashboard_filtered telemetry" do
      expect(TelemetryService).to receive(:capture).with(
        "dashboard_filtered",
        { period: "day" }
      )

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
      expect(response.body).to include("- R$ 1.050,00")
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

    it "persists active period selection and ref_date in session" do
      get dashboard_path, params: { period: "year", date: "2026-05-15" }
      expect(session[:dashboard_period]).to eq("year")
      expect(session[:dashboard_ref_date]).to eq("2026-05-15")
      expect(controller.instance_variable_get(:@ref_date)).to eq(Date.new(2026, 5, 15))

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

  describe "List filtering, sorting, and grouping (Activity 34017456)" do
    before do
      sign_in(user)

      create(:transaction, :income, user: user, title: "Salário Empresa A", amount: BigDecimal("6000.00"), occurred_at: Time.current.beginning_of_month + 1.day)
      create(:transaction, :expense, user: user, title: "Supermercado Semanal", amount: BigDecimal("450.00"), payment_method: "pix", occurred_at: Time.current.beginning_of_month + 2.days)
      create(:transaction, :expense, user: user, title: "Energia Elétrica", amount: BigDecimal("180.00"), payment_method: "boleto", occurred_at: Time.current.beginning_of_month + 2.days)
      create(:transaction, :expense, user: user, title: "Farmácia Centro", amount: BigDecimal("95.00"), payment_method: "debit", occurred_at: Time.current.beginning_of_month + 3.days)
    end

    describe "filter by transaction_type" do
      it "filters only income transactions when transaction_type=income" do
        get dashboard_path, params: { transaction_type: "income" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Salário Empresa A")
        expect(response.body).not_to include("Supermercado Semanal")
        expect(response.body).not_to include("Energia Elétrica")
        expect(response.body).to include("1 registro")
      end

      it "filters only expense transactions when transaction_type=expense" do
        get dashboard_path, params: { transaction_type: "expense" }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("Salário Empresa A")
        expect(response.body).to include("Supermercado Semanal")
        expect(response.body).to include("Energia Elétrica")
        expect(response.body).to include("Farmácia Centro")
        expect(response.body).to include("3 registros")
      end
    end

    describe "filter by payment_method" do
      it "filters transactions by specific payment method" do
        get dashboard_path, params: { payment_method: "pix" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Supermercado Semanal")
        expect(response.body).not_to include("Energia Elétrica")
        expect(response.body).not_to include("Farmácia Centro")
      end
    end

    describe "filter by textual search (query)" do
      it "filters transactions matching query in title case-insensitively" do
        get dashboard_path, params: { query: "supermercado" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Supermercado Semanal")
        expect(response.body).not_to include("Energia Elétrica")
        expect(response.body).not_to include("Salário Empresa A")
      end

      it "renders empty state message when no transactions match query" do
        get dashboard_path, params: { query: "Inexistente XYZ" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Nenhuma movimentação corresponde aos filtros selecionados.")
      end
    end

    describe "sorting" do
      it "orders transactions by amount descending when sort=amount_desc" do
        get dashboard_path, params: { sort: "amount_desc" }

        expect(response).to have_http_status(:ok)
        pos_salary = response.body.index("Salário Empresa A")
        pos_supermarket = response.body.index("Supermercado Semanal")
        pos_energy = response.body.index("Energia Elétrica")
        pos_pharmacy = response.body.index("Farmácia Centro")

        expect(pos_salary).to be < pos_supermarket
        expect(pos_supermarket).to be < pos_energy
        expect(pos_energy).to be < pos_pharmacy
      end

      it "orders transactions by title ascending when sort=title_asc" do
        get dashboard_path, params: { sort: "title_asc" }

        expect(response).to have_http_status(:ok)
        pos_energy = response.body.index("Energia Elétrica")
        pos_pharmacy = response.body.index("Farmácia Centro")
        pos_salary = response.body.index("Salário Empresa A")
        pos_supermarket = response.body.index("Supermercado Semanal")

        expect(pos_energy).to be < pos_pharmacy
        expect(pos_pharmacy).to be < pos_salary
        expect(pos_salary).to be < pos_supermarket
      end
    end

    describe "grouping with subtotals" do
      it "groups transactions by day and calculates group subtotals when group_by=day" do
        get dashboard_path, params: { group_by: "day" }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("translation missing")
        # Subtotais somados por grupo no dia 2: Supermercado (450) + Energia (180) = 630 de saídas
        expect(response.body).to include("Saídas: -R$ 630,00")
        expect(response.body).to include("Subtotal: -R$ 630,00")
        # Subtotais do dia 1: Salário (6000)
        expect(response.body).to include("Entradas: +R$ 6.000,00")
      end

      it "groups transactions by month and calculates group subtotals when group_by=month" do
        get dashboard_path, params: { group_by: "month" }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("translation missing")
        # 4 lançamentos no mês
        expect(response.body).to include("(4 lançamentos)")
        # Entradas no mês: +R$ 6.000,00
        expect(response.body).to include("Entradas: +R$ 6.000,00")
        # Saídas no mês: 450 + 180 + 95 = 725
        expect(response.body).to include("Saídas: -R$ 725,00")
        # Subtotal líquido: 6000 - 725 = 5275
        expect(response.body).to include("Subtotal: R$ 5.275,00")
      end
    end

    describe "Turbo Frame reactivity" do
      it "responds to Turbo-Frame transactions_list requests with the filtered frame" do
        get dashboard_path, params: { query: "Energia" }, headers: { "Turbo-Frame" => "transactions_list" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to match(/<turbo-frame [^>]*id="transactions_list"/)
        expect(response.body).to include("Energia Elétrica")
        expect(response.body).not_to include("Supermercado Semanal")
      end
    end

    describe "Multi-tenant isolation under filter/sort/group" do
      let(:tenant2) { create(:user, email: "other_tenant@example.com") }

      before do
        create(:transaction, :income, user: tenant2, title: "Supermercado Semanal", amount: BigDecimal("9999.00"), occurred_at: Time.current)
      end

      it "never includes records from other tenants when searching with matching terms" do
        get dashboard_path, params: { query: "Supermercado" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("R$ 450,00")
        expect(response.body).not_to include("9999.00")
        expect(response.body).not_to include("R$ 9.999,00")
      end
    end

    describe "I18n English support" do
      it "renders the filter bar and empty filtered message in English when locale is en" do
        get change_locale_path("en")
        get dashboard_path, params: { query: "NonExistent" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Search by title...")
        expect(response.body).to include("Type: All")
        expect(response.body).to include("No transactions match the selected filters.")
      end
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
        expect(response.body).to include("Despesas por Pagamento")
      end

      it "renders chart titles and payment labels in English when locale is en" do
        get dashboard_path, params: { locale: "en" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Cash Flow")
        expect(response.body).to include("Expenses by Payment")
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
