# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::UsersController", type: :request do
  let(:admin_user) { create(:user, :admin, name: "Admin Boss", email: "boss@example.com") }
  let(:regular_user) { create(:user, name: "Normal Dev", username: "normal_dev", email: "normal@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Access restrictions" do
    it "returns 404 not found for unauthenticated users" do
      get "/admin/users"
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 not found for non-admin users" do
      sign_in(regular_user)

      get "/admin/users"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /admin/users" do
    let!(:other_admin) { create(:user, :admin, name: "Second Admin", username: "admin_two") }
    let!(:other_user) { create(:user, name: "Carlos Silva", username: "carlos_silva", email: "carlos@example.com") }

    before do
      sign_in(admin_user)
    end

    it "lists all users by default with their subscription plan badges" do
      get admin_users_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Admin Boss")
      expect(response.body).to include("Carlos Silva")
      expect(response.body).to include("Second Admin")
      expect(response.body).to include("Gratuito")
    end

    it "filters users by search query" do
      get admin_users_path, params: { q: "Carlos" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Carlos Silva")
      expect(response.body).not_to include("Second Admin")
    end

    it "filters users by role admin" do
      get admin_users_path, params: { role: "admin" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Admin Boss")
      expect(response.body).to include("Second Admin")
      expect(response.body).not_to include("Carlos Silva")
    end

    it "filters users by role regular" do
      get admin_users_path, params: { role: "regular" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Carlos Silva")
      expect(response.body).not_to include("Second Admin")
    end

    it "renders empty state with colspan=7 and translates admin users index in English" do
      post change_locale_path(locale: "en")
      get admin_users_path, params: { q: "NoMatchingUserXYZ" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('colspan="7"')
      expect(response.body).to include("No users found for the specified search criteria.")

      get admin_users_path
      expect(response.body).to include("View")
      expect(response.body).to include("You")
      expect(response.body).to include("Make Admin")
      expect(response.body).to include("Revoke Admin")
    end
  end

  describe "GET /admin/users/:id" do
    before do
      sign_in(admin_user)
      create(:transaction, :income, user: regular_user, title: "Freelance", amount: 3000)
      create(:recurrence, user: regular_user, title: "Streaming", amount: 50)
    end

    it "displays user details, financial KPI metrics, transactions and recurrences" do
      get admin_user_path(regular_user)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Normal Dev")
      expect(response.body).to include("normal@example.com")
      expect(response.body).to include("Freelance")
      expect(response.body).to include("Streaming")
      expect(response.body).to include("Plano de Assinatura &amp; Funcionalidades")
      expect(response.body).to include("Recorrências Automáticas")
    end

    it "renders user details KPIs and sections localized in English" do
      post change_locale_path(locale: "en")
      get admin_user_path(regular_user)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Total Income")
      expect(response.body).to include("Total Expenses")
      expect(response.body).to include("Historical Balance")
      expect(response.body).to include("Latest Transactions (1 of 1)")
      expect(response.body).to include("Recurrence Rules (1 of 1)")
      expect(response.body).not_to include("Total Receitas")
    end
  end

  describe "PATCH /admin/users/:id" do
    let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
    let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

    before do
      sign_in(admin_user)
    end

    it "updates user plan successfully" do
      patch admin_user_path(regular_user), params: {
        user: { plan_id: pro_plan.id }
      }

      expect(response).to redirect_to(admin_user_path(regular_user))
      follow_redirect!
      expect(flash[:notice]).to eq("Plano e funcionalidades atualizados com sucesso.")

      regular_user.reload
      expect(regular_user.plan).to eq(pro_plan)
      expect(regular_user.can_use_feature?(:recurrences)).to be true
    end

    it "overrides allowed features individually with checkbox list" do
      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: pro_plan.id,
          custom_features_enabled: "1",
          features: %w[export_reports custom_categories]
        }
      }

      expect(response).to redirect_to(admin_user_path(regular_user))
      follow_redirect!

      regular_user.reload
      expect(regular_user.custom_features_override?).to be true
      expect(regular_user.can_use_feature?(:export_reports)).to be true
      expect(regular_user.can_use_feature?(:custom_categories)).to be true
      # Recurrences was NOT checked, so it is disabled for this user even though plan has it
      expect(regular_user.can_use_feature?(:recurrences)).to be false
    end

    it "clears overrides when custom_features_enabled is unchecked (0)" do
      regular_user.update!(custom_features: { "recurrences" => true })

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: pro_plan.id,
          custom_features_enabled: "0"
        }
      }

      expect(response).to redirect_to(admin_user_path(regular_user))
      regular_user.reload
      expect(regular_user.custom_features_override?).to be false
      expect(regular_user.custom_features).to eq({})
    end

    it "resets features to plan defaults when reset_features param is passed" do
      regular_user.update!(plan: pro_plan, custom_features: { "recurrences" => false, "advanced_charts" => false })
      expect(regular_user.custom_features_override?).to be true

      patch admin_user_path(regular_user), params: { reset_features: true }

      expect(response).to redirect_to(admin_user_path(regular_user))
      follow_redirect!
      expect(flash[:notice]).to eq("Funcionalidades restauradas para os padrões do plano com sucesso.")

      regular_user.reload
      expect(regular_user.custom_features_override?).to be false
      expect(regular_user.custom_features).to eq({})
      expect(regular_user.can_use_feature?(:recurrences)).to be true
    end

    it "renders unprocessable_entity when update is invalid" do
      allow_any_instance_of(User).to receive(:update).and_return(false)

      patch admin_user_path(regular_user), params: {
        user: { plan_id: pro_plan.id }
      }

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PATCH /admin/users/:id/toggle_admin" do
    before do
      sign_in(admin_user)
    end

    it "promotes a regular user to admin" do
      expect(regular_user.admin?).to be false

      patch toggle_admin_admin_user_path(regular_user)

      expect(response).to redirect_to(admin_users_path)
      follow_redirect!
      expect(flash[:notice]).to include("promovido a Administrador")

      regular_user.reload
      expect(regular_user.admin?).to be true
    end

    it "demotes an admin user to regular" do
      target_admin = create(:user, :admin, name: "Demote Me")

      patch toggle_admin_admin_user_path(target_admin)

      expect(response).to redirect_to(admin_users_path)
      follow_redirect!
      expect(flash[:notice]).to include("alterado para Usuário comum")

      target_admin.reload
      expect(target_admin.admin?).to be false
    end

    it "prevents the logged-in admin from demoting themselves" do
      patch toggle_admin_admin_user_path(admin_user)

      expect(response).to redirect_to(admin_users_path)
      follow_redirect!
      expect(flash[:alert]).to eq("Você não pode revogar seu próprio privilégio de administrador.")

      admin_user.reload
      expect(admin_user.admin?).to be true
    end
  end
end
