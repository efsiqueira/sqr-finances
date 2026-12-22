# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PRD-002 UI/UX Modernization Contracts", type: :request do
  let(:user) { create(:user, name: "Ada Lovelace", username: "ada_qa", email: "ada_qa@example.com") }
  let(:admin) { create(:user, :admin, name: "Admin QA", username: "admin_qa", email: "admin_qa@example.com") }

  def sign_in(account)
    post login_path, params: { login: account.email, password: account.password }
  end

  describe "US-01 & US-02: Unauthenticated Auth Shell, Header h-9 Alignment and Mobile Inputs >= 16px" do
    it "renders /login with harmonized h-9 controls, mobile-safe 16px inputs, and zero AI clichés" do
      get login_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("h-9")
      expect(response.body).to include("text-base md:text-sm")
      expect(response.body).to include("ui-card")
      expect(response.body).not_to include("bg-gradient-")
      expect(response.body).not_to include("animate-pulse")
    end

    it "renders /signup with harmonized h-9 controls and mobile-safe 16px inputs" do
      get signup_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("h-9")
      expect(response.body).to include("text-base md:text-sm")
      expect(response.body).not_to include("bg-gradient-")
      expect(response.body).not_to include("animate-pulse")
    end
  end

  describe "US-02, US-03, US-05 & US-07: Authenticated Dashboard, Header, Drawer, Single-DOM Grid & Filters" do
    before do
      sign_in(user)
      create(:transaction, :expense, user: user, title: "Supermercado QA", amount: 210.50, payment_method: "pix", occurred_at: Date.current)
    end

    it "renders harmonized h-9 header, consolidated account menu, and mobile bottom bar with safe-area" do
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('aria-haspopup="menu"')
      expect(response.body).to include('role="menu"')
      expect(response.body).to include("safe-area-bottom")
      expect(response.body).to include("min-w-11 min-h-11")
      expect(response.body).to include("pb-28 md:pb-8")
      expect(response.body).not_to include("bg-gradient-")
      expect(response.body).not_to include("animate-pulse")
    end

    it "renders intelligent temporal toolbar with on-demand Personalizado popover and Today shortcut outside current period" do
      get dashboard_path(period: "month", date: 2.months.ago.to_date.iso8601)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('role="tablist"')
      expect(response.body).to include('aria-haspopup="dialog"')
      expect(response.body).to include("Período anterior")
      expect(response.body).to include("Próximo período")
      expect(response.body).to include("Hoje")
    end

    it "renders Floating Sheet Drawer (456px, 16px offset, 24px radius, full-viewport backdrop) and Mobile Bottom Sheet + FAB" do
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="transaction_drawer_container"')
      expect(response.body).to include('role="dialog"')
      expect(response.body).to include('aria-modal="true"')
      expect(response.body).to include("sm:w-[456px]")
      expect(response.body).to include("sm:top-4 sm:right-4 sm:bottom-4")
      expect(response.body).to include("sm:rounded-[24px]")
      expect(response.body).to include("rounded-t-[28px]")
      expect(response.body).to include("max-h-[92dvh]")
      expect(response.body).to include("fab-bottom-offset")
    end

    it "renders Single-DOM Responsive Grid without desktop double-scroll and collapsible mobile filters with active count badge" do
      get dashboard_path(transaction_type: "expense", payment_method: "pix")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('role="table"')
      expect(response.body).to include('role="rowgroup"')
      expect(response.body).to include('role="row"')
      expect(response.body).to include('aria-controls="secondary_transaction_filters"')
      expect(response.body).to include('data-controller="filter-form disclosure"')
      expect(response.body).not_to include("max-h-[calc(100vh")
    end
  end

  describe "US-06: Recurrences Full-Width Layout, Drawer & FAB" do
    before { sign_in(user) }

    it "renders full-width recurrences list with unified drawer and mobile FAB without static sidebar form" do
      get recurrences_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="recurrence_drawer_container"')
      expect(response.body).to include('id="recurrence_form_container"')
      expect(response.body).to include("fab-bottom-offset")
      expect(response.body).not_to include("lg:col-span-4")
      expect(response.body).not_to include("animate-pulse")
      expect(response.body).not_to include("bg-gradient-")
    end
  end

  describe "US-08: Admin Panel Design System Parity & 7-Column Table" do
    before { sign_in(admin) }

    it "renders admin overview and users table with neutral accent and zero purple gradients" do
      get admin_root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("bg-admin-accent-bg")
      expect(response.body).not_to include("bg-gradient-")
      expect(response.body).not_to include("animate-pulse")

      get admin_users_path(q: "NoSuchUserXYZ")
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('colspan="7"')
    end
  end

  describe "BUG-01 Regression Guards: Drawer turbo_frame flex layout preservation on Turbo Stream mutations" do
    before { sign_in(user) }

    it "preserves flex layout classes on #transaction_form_container after PATCH /transactions/:id" do
      pending "BUG-01: app/views/transactions/update.turbo_stream.erb replaces #transaction_form_container without flex flex-col flex-1 min-h-0"
      tx = create(:transaction, :expense, user: user, title: "Almoço", amount: 40, payment_method: "pix")

      patch transaction_path(tx), params: { transaction: { title: "Almoço Editado" } }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      uses_update = response.body.include?('<turbo-stream action="update" target="transaction_form_container">')
      preserves_flex = response.body.include?('id="transaction_form_container" class="flex flex-col flex-1 min-h-0"') ||
                       response.body.include?('class="flex flex-col flex-1 min-h-0" id="transaction_form_container"')
      expect(uses_update || preserves_flex).to be(true)
    end

    it "preserves flex layout classes on #recurrence_form_container after POST /recurrences" do
      pending "BUG-01: app/views/recurrences/create.turbo_stream.erb replaces #recurrence_form_container without flex flex-col flex-1 min-h-0"
      post recurrences_path, params: {
        recurrence: {
          title: "Academia",
          amount: 120,
          transaction_type: "expense",
          payment_method: "pix",
          frequency: "monthly",
          start_date: Date.current
        }
      }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      uses_update = response.body.include?('<turbo-stream action="update" target="recurrence_form_container">')
      preserves_flex = response.body.include?('id="recurrence_form_container" class="flex flex-col flex-1 min-h-0"') ||
                       response.body.include?('class="flex flex-col flex-1 min-h-0" id="recurrence_form_container"')
      expect(uses_update || preserves_flex).to be(true)
    end

    it "preserves flex layout classes on #recurrence_form_container after PATCH /recurrences/:id" do
      pending "BUG-01: app/views/recurrences/update.turbo_stream.erb replaces #recurrence_form_container without flex flex-col flex-1 min-h-0"
      rec = create(:recurrence, user: user, title: "Internet", amount: 100)

      patch recurrence_path(rec), params: { recurrence: { title: "Internet Fibra" } }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      uses_update = response.body.include?('<turbo-stream action="update" target="recurrence_form_container">')
      preserves_flex = response.body.include?('id="recurrence_form_container" class="flex flex-col flex-1 min-h-0"') ||
                       response.body.include?('class="flex flex-col flex-1 min-h-0" id="recurrence_form_container"')
      expect(uses_update || preserves_flex).to be(true)
    end
  end
end
