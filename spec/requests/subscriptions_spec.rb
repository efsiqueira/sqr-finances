# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SubscriptionsController", type: :request do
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

  let(:user) { create(:user, plan: free_plan, password: "Password123!") }

  def sign_in(account)
    post login_path, params: { login: account.email, password: "Password123!" }
  end

  describe "authentication" do
    it "redirects unauthenticated requests to login" do
      patch subscription_path, params: { target_plan_key: pro_plan.key }
      expect(response).to redirect_to(login_path)
    end
  end

  describe "PATCH /subscription" do
    before { sign_in(user) }

    it "changes plan via self_service, clears custom_features and returns turbo_stream updates" do
      user.update!(custom_features: { "custom_categories" => true })

      expect do
        patch subscription_path, params: {
          target_plan_key: pro_plan.key,
          expected_from_plan_id: free_plan.id
        }, as: :turbo_stream
      end.to change(PlanChangeLog, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq(Mime[:turbo_stream])
      expect(response.body).to include('target="current_plan_card"')
      expect(response.body).to include('target="plans_grid"')
      expect(response.body).to include('target="plans_comparison"')
      expect(response.body).to include('target="plans_history"')
      expect(response.body).to include('target="header_user_info"')
      expect(response.body).to include('targets="[data-profile-info]"')
      expect(response.body).to include('targets="[data-account-menu-plan-badge]"')
      expect(response.body).to include('target="flash_messages"')
      expect(response.body).to include("Plano alterado")

      user.reload
      expect(user.plan_id).to eq(pro_plan.id)
      expect(user.active_subscription.plan_id).to eq(pro_plan.id)
      expect(user.custom_features).to eq({})

      log = PlanChangeLog.last
      expect(log.source).to eq("self_service")
      expect(log.changed_by_id).to eq(user.id)
      expect(log.custom_features_cleared).to be(true)
    end

    it "never accepts user_id parameter to change another user plan" do
      other_user = create(:user, plan: free_plan, password: "Password123!")

      patch subscription_path, params: {
        user_id: other_user.id,
        target_plan_key: enterprise_plan.key,
        expected_from_plan_id: free_plan.id
      }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      expect(user.reload.plan_id).to eq(enterprise_plan.id)
      expect(other_user.reload.plan_id).to eq(free_plan.id)
    end

    it "handles noop when selecting the current plan without creating a log" do
      expect do
        patch subscription_path, params: {
          target_plan_key: free_plan.key,
          expected_from_plan_id: free_plan.id
        }, as: :turbo_stream
      end.not_to change(PlanChangeLog, :count)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Nada mudou")
    end

    it "returns 422, re-renders drawer frame and syncs background sections on concurrent plan conflict" do
      user.update!(plan: pro_plan)

      expect do
        patch subscription_path, params: {
          target_plan_key: enterprise_plan.key,
          expected_from_plan_id: free_plan.id
        }, as: :turbo_stream
      end.not_to change(PlanChangeLog, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('target="plan_change_drawer_frame"')
      expect(response.body).to include('target="current_plan_card"')
      expect(response.body).to include('target="plans_grid"')
      expect(response.body).to include('target="plans_comparison"')
      expect(response.body).to include('target="plans_history"')
      expect(response.body).to include('target="header_user_info"')
      expect(response.body).to include('targets="[data-profile-info]"')
      expect(response.body).to include('targets="[data-account-menu-plan-badge]"')
      expect(response.body).to include('role="alert"')
      expect(response.body).to include("data-drawer-autofocus")
      expect(response.body).to include("O plano mudou enquanto você revisava")
      expect(response.body).to include(I18n.t("billing.errors.plan_changed_concurrently", locale: :"pt-BR"))
    end

    it "renders 422 conflict alert in English when locale is en" do
      user.update!(plan: pro_plan)

      patch subscription_path, params: {
        locale: :en,
        target_plan_key: enterprise_plan.key,
        expected_from_plan_id: free_plan.id
      }, as: :turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Your plan changed while you were reviewing")
      expect(response.body).to include(I18n.t("billing.errors.plan_changed_concurrently", locale: :en))
      expect(response.body).not_to include("Atualizamos as informações abaixo")
    end

    it "renders invalid error toast in English when locale is en" do
      invalid_result = Billing::Result.invalid(
        error_code: :inactive_target_plan,
        error_message: I18n.t("billing.errors.inactive_target_plan", locale: :en)
      )
      allow(Billing::ChangePlanService).to receive(:call).and_return(invalid_result)

      patch subscription_path, params: {
        locale: :en,
        target_plan_key: enterprise_plan.key,
        expected_from_plan_id: free_plan.id
      }, as: :turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("The selected plan is not available for self-service.")
      expect(response.body).not_to include("O plano selecionado não está disponível")
    end

    it "returns 404 for unknown or inactive target plan" do
      inactive = create(:plan, key: "hidden_vip", name: "Hidden VIP", price_cents: 9900, active: false, sort_order: 99)

      patch subscription_path, params: { target_plan_key: "missing" }, as: :turbo_stream
      expect(response).to have_http_status(:not_found)

      patch subscription_path, params: { target_plan_key: inactive.key }, as: :turbo_stream
      expect(response).to have_http_status(:not_found)
    end
  end
end
