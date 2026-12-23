# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PlansController", type: :request do
  let!(:free_plan) do
    Plan.find_by(key: "free") || create(:plan, key: "free", name: "Free", price_cents: 0, features: [], active: true, sort_order: 10)
  end
  let!(:pro_plan) do
    Plan.find_by(key: "pro") || create(:plan, key: "pro", name: "Pro", price_cents: 2990,
                                               features: %w[recurrences advanced_charts export_reports], active: true, sort_order: 20)
  end
  let!(:enterprise_plan) do
    Plan.find_by(key: "enterprise") || create(:plan, key: "enterprise", name: "Enterprise", price_cents: 7990,
                                                      features: Plan::AVAILABLE_FEATURES, active: true, sort_order: 30)
  end

  let(:user) { create(:user, plan: pro_plan, password: "Password123!") }

  def sign_in(account)
    post login_path, params: { login: account.email, password: "Password123!" }
  end

  describe "authentication" do
    it "redirects unauthenticated requests to login on GET /plans" do
      get plans_path
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated requests to login on GET /plans/:key/review" do
      get review_plan_path(pro_plan.key)
      expect(response).to redirect_to(login_path)
    end
  end

  describe "GET /plans" do
    before { sign_in(user) }

    it "renders the current plan summary, active plan cards, accessible comparison and empty history" do
      get plans_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Planos")
      expect(response.body).to include('id="current_plan_card"')
      expect(response.body).to include('data-drawer-focus-fallback')
      expect(response.body).to include('id="plans_grid"')
      expect(response.body).to include('id="plans_comparison"')
      expect(response.body).to include('id="plans_history"')
      expect(response.body).to include("Gratuito")
      expect(response.body).to include("Pro")
      expect(response.body).to include("Enterprise")
      expect(response.body).to include("4 de 6")
      expect(response.body).to include("Em breve")
      expect(response.body).to include("Nenhuma troca de plano registrada ainda.")
      expect(response.body).to include('aria-current="page"')
      expect(response.body).to include('id="plan_change_drawer"')
      expect(response.body).to include('<th scope="col"')
      expect(response.body).to include('<th scope="row"')
      expect(response.body).to include("Incluso")
      expect(response.body).to include("Não incluso")
      # Must NOT include Plans in mobile bottom_nav
      bottom_nav_html = response.body[/<nav[^>]*aria-label="Mobile navigation".*?<\/nav>/m]
      expect(bottom_nav_html).not_to include(plans_path) if bottom_nav_html
    end

    it "shows custom override banner when user has custom_features" do
      user.update!(custom_features: { "custom_categories" => true })

      get plans_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Personalizado")
      expect(response.body).to include("Personalizado pelo administrador")
    end

    it "shows off-grid badge and warning when current plan is inactive" do
      courtesy_plan = create(:plan, key: "courtesy", name: "Cortesia", price_cents: 0, features: %w[recurrences], active: false, sort_order: 99)
      user.update!(plan: courtesy_plan)

      get plans_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Cortesia")
      expect(response.body).to include("Fora da grade pública")
      expect(response.body).to include("Definidos pelo admin")
      expect(response.body).not_to include(review_plan_path(courtesy_plan.key))
    end

    it "renders history entries only for Current.user in descending order" do
      other_user = create(:user, plan: free_plan, password: "Password123!")
      PlanChangeLog.create!(
        user: other_user, from_plan: free_plan, to_plan: enterprise_plan,
        changed_by: other_user, source: "self_service", previous_price_cents: 0, new_price_cents: 7990
      )
      PlanChangeLog.create!(
        user: user, from_plan: free_plan, to_plan: pro_plan,
        changed_by: user, source: "self_service", custom_features_cleared: true,
        previous_price_cents: 0, new_price_cents: 2990
      )

      get plans_path

      expect(response).to have_http_status(:ok)
      history_html = response.body[/<section id="plans_history".*?<\/section>/m]
      expect(history_html).to be_present
      expect(history_html).to include("Personalizações restauradas ao padrão do plano")
      expect(history_html).to include("Você")
      expect(history_html).not_to include("Enterprise")
    end

    { "pt-BR" => "20/12/2026 · 11:05", "en" => "12/20/2026 · 11:05" }.each do |locale, expected|
      it "shows the history date with year in #{locale}" do
        PlanChangeLog.create!(
          user: user, from_plan: free_plan, to_plan: pro_plan,
          changed_by: user, source: "self_service", previous_price_cents: 0, new_price_cents: 2990,
          created_at: Time.zone.local(2026, 12, 20, 11, 5)
        )

        get plans_path, params: { locale: locale }

        expect(response.body[/<section id="plans_history".*?<\/section>/m]).to include(expected)
      end
    end

    it "supports English locale" do
      get plans_path, params: { locale: :en }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Plans")
      expect(response.body).to include("Coming soon")
      expect(response.body).to include("4 of 6")
      expect(response.body).to include("No plan changes recorded yet.")
    end
  end

  describe "GET /plans/:key/review" do
    before { sign_in(user) }

    it "renders upgrade review drawer frame with gained features and no-charge notice" do
      get review_plan_path(enterprise_plan.key)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="plan_change_drawer_frame"')
      expect(response.body).to include("Revisar troca de plano")
      expect(response.body).to include("Transações Ilimitadas")
      expect(response.body).to include("Categorias Personalizadas")
      expect(response.body).to include("Sem cobrança agora")
      expect(response.body).not_to include("Seus dados continuam seguros")
      expect(response.body).not_to include("Suas personalizações serão removidas")
    end

    it "wires the submitting state to lock dismiss controls and show a spinner" do
      get review_plan_path(enterprise_plan.key)

      expect(response.body).to include("drawer#handleSubmitStart")
      expect(response.body.scan('data-drawer-target="dismiss"').size).to eq(2)
      expect(response.body).to include("animate-spin")
      expect(response.body).to include("group-disabled:inline-flex")
      expect(response.body).to include("Aplicando troca")
    end

    it "renders downgrade review drawer with data safety and custom_features warnings" do
      user.update!(custom_features: { "unlimited_transactions" => true })

      get review_plan_path(free_plan.key)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Recorrências Automáticas")
      expect(response.body).to include("Seus dados continuam seguros")
      expect(response.body).to include("Suas personalizações serão removidas")
    end

    it "returns 404 for unknown or inactive plan" do
      inactive = create(:plan, key: "legacy_vip", name: "Legacy VIP", price_cents: 5000, active: false, sort_order: 99)

      get review_plan_path("does-not-exist")
      expect(response).to have_http_status(:not_found)

      get review_plan_path(inactive.key)
      expect(response).to have_http_status(:not_found)
    end
  end
end
