# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::UsersController", type: :request do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }
  let!(:enterprise_plan) { Plan.find_by(key: "enterprise") || create(:plan, :enterprise) }

  let(:admin_user) { create(:user, :admin, name: "Admin Boss", email: "boss@example.com", plan: free_plan) }
  let(:regular_user) { create(:user, name: "Normal Dev", username: "normal_dev", email: "normal@example.com", plan: free_plan) }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Access restrictions" do
    it "returns 404 not found for unauthenticated users" do
      get "/admin/users"
      expect(response).to have_http_status(:not_found)

      patch "/admin/users/#{regular_user.id}", params: { user: { plan_id: pro_plan.id, reason: "Teste" } }
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 not found for non-admin users" do
      sign_in(regular_user)

      get "/admin/users"
      expect(response).to have_http_status(:not_found)

      get "/admin/users/#{regular_user.id}"
      expect(response).to have_http_status(:not_found)

      patch "/admin/users/#{regular_user.id}", params: { user: { plan_id: pro_plan.id, reason: "Teste" } }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /admin/users" do
    let!(:other_admin) { create(:user, :admin, name: "Second Admin", username: "admin_two", plan: enterprise_plan) }
    let!(:other_user) do
      create(:user, name: "Carlos Silva", username: "carlos_silva", email: "carlos@example.com", plan: pro_plan, custom_features: { "export_reports" => false })
    end

    before do
      sign_in(admin_user)
    end

    it "lists all users by default with plan badges and custom override indicator" do
      get admin_users_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Admin Boss")
      expect(response.body).to include("Carlos Silva")
      expect(response.body).to include("Second Admin")
      expect(response.body).to include("Gratuito")
      expect(response.body).to include("Pro")
      expect(response.body).to include("Enterprise")
      expect(response.body).to include("Personalizado")
      expect(response.body).not_to include("bg-purple", "text-purple", "bg-gradient")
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

    it "filters users by plan key and composes with search and role" do
      get admin_users_path, params: { plan: "pro" }

      expect(response).to have_http_status(:ok)
      tbody = Nokogiri::HTML(response.body).at_css("tbody").text
      expect(tbody).to include("Carlos Silva")
      expect(tbody).not_to include("Second Admin")
      expect(tbody).not_to include("Admin Boss")

      get admin_users_path, params: { plan: "enterprise", role: "admin" }
      expect(response).to have_http_status(:ok)
      tbody = Nokogiri::HTML(response.body).at_css("tbody").text
      expect(tbody).to include("Second Admin")
      expect(tbody).not_to include("Carlos Silva")
      expect(tbody).not_to include("Admin Boss")

      get admin_users_path, params: { plan: "nonexistent" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('colspan="7"')
    end

    it "renders empty state with colspan=7 and translates admin users index in English" do
      post change_locale_path(locale: "en")
      get admin_users_path, params: { q: "NoMatchingUserXYZ" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('colspan="7"')
      expect(response.body).to include("No users found for the specified search criteria.")
      expect(response.body).to include("All plans")

      get admin_users_path
      expect(response.body).to include("View")
      expect(response.body).to include("You")
      expect(response.body).to include("Make Admin")
      expect(response.body).to include("Revoke Admin")
      expect(response.body).to include("Customized")
    end
  end

  describe "GET /admin/users/:id" do
    before do
      sign_in(admin_user)
      create(:transaction, :income, user: regular_user, title: "Freelance", amount: 3000)
      create(:recurrence, user: regular_user, title: "Streaming", amount: 50, active: true)
      create(:recurrence, user: regular_user, title: "Paused Plan", amount: 30, active: false)
    end

    it "displays user details, KPIs, plan management with impact preview, history empty state and no purple/gradients" do
      get admin_user_path(regular_user)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Normal Dev")
      expect(response.body).to include("normal@example.com")
      expect(response.body).to include("Freelance")
      expect(response.body).to include("Streaming")
      expect(response.body).to include("Plano e recursos")
      expect(response.body).to include("Prévia de impacto")
      expect(response.body).to include("Personalizar recursos individuais")
      expect(response.body).to include("Histórico de alterações de plano")
      expect(response.body).to include("Nenhuma alteração de plano registrada ainda.")
      expect(response.body).to include("Recorrências Automáticas")
      expect(response.body).not_to include("bg-purple", "text-purple", "bg-gradient")

      doc = Nokogiri::HTML(response.body)
      new_plan_badges = doc.css('[data-plan-override-target="newPlanBadge"]')
      expect(new_plan_badges.size).to eq(2)
      new_plan_badges.each do |badge|
        classes = badge["class"].to_s.split
        expect(classes).to include("hidden")
        expect(classes).not_to include("inline-flex")
      end
    end

    it "displays audit plan change history entries ordered newest first" do
      Billing::ChangePlanService.call(
        user: regular_user,
        target_plan: pro_plan,
        actor: regular_user,
        source: "self_service"
      )
      regular_user.update!(custom_features: { "recurrences" => false })
      Billing::ChangePlanService.call(
        user: regular_user,
        target_plan: enterprise_plan,
        actor: admin_user,
        source: "admin",
        reason: "Cortesia comercial aprovada"
      )

      get admin_user_path(regular_user)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Cortesia comercial aprovada")
      expect(response.body).to include("Admin Boss")
      expect(response.body).to include("boss@example.com")
      expect(response.body).to include("Personalizações removidas")
      expect(response.body).to include("Self-service")
      expect(response.body.index("Cortesia comercial aprovada")).to be < response.body.index("Self-service")
    end

    it "renders user details KPIs, plan card and history localized in English" do
      post change_locale_path(locale: "en")
      get admin_user_path(regular_user)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Total Income")
      expect(response.body).to include("Total Expenses")
      expect(response.body).to include("Historical Balance")
      expect(response.body).to include("Latest Transactions (1 of 1)")
      expect(response.body).to include("Recurrence Rules (2 of 2)")
      expect(response.body).to include("Plan and features")
      expect(response.body).to include("Impact preview")
      expect(response.body).to include("Plan change history")
      expect(response.body).to include("No plan changes recorded yet.")
      expect(response.body).not_to include("Total Receitas")
    end
  end

  describe "PATCH /admin/users/:id" do
    before do
      sign_in(admin_user)
    end

    it "changes user plan via Billing::ChangePlanService, syncs subscription, clears custom_features and logs history (PEND-01)" do
      regular_user.update!(custom_features: { "recurrences" => true })

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: enterprise_plan.id,
          expected_from_plan_id: free_plan.id,
          reason: "Upgrade solicitado pelo suporte"
        }
      }

      expect(response).to redirect_to(admin_user_path(regular_user))
      follow_redirect!
      expect(flash[:notice]).to eq("Plano e funcionalidades atualizados com sucesso.")

      regular_user.reload
      expect(regular_user.plan).to eq(enterprise_plan)
      expect(regular_user.active_subscription.plan).to eq(enterprise_plan)
      expect(regular_user.custom_features).to eq({})
      expect(regular_user.custom_features_override?).to be false

      expect(regular_user.plan_change_logs.count).to eq(1)
      log = regular_user.plan_change_logs.first
      expect(log.from_plan).to eq(free_plan)
      expect(log.to_plan).to eq(enterprise_plan)
      expect(log.changed_by).to eq(admin_user)
      expect(log.source).to eq("admin")
      expect(log.reason).to eq("Upgrade solicitado pelo suporte")
      expect(log.custom_features_cleared).to be true
      expect(log.previous_price_cents).to eq(0)
      expect(log.new_price_cents).to eq(7990)
    end

    it "allows admin to change their own plan recording admin source" do
      patch admin_user_path(admin_user), params: {
        user: {
          plan_id: pro_plan.id,
          expected_from_plan_id: free_plan.id,
          reason: "Teste interno da conta admin"
        }
      }

      expect(response).to redirect_to(admin_user_path(admin_user))
      admin_user.reload
      expect(admin_user.plan).to eq(pro_plan)
      expect(admin_user.active_subscription.plan).to eq(pro_plan)
      expect(admin_user.plan_change_logs.last.source).to eq("admin")
      expect(admin_user.plan_change_logs.last.changed_by).to eq(admin_user)
    end

    it "returns 422 preserving selection and renders inline alert when reason is blank" do
      regular_user.update!(custom_features: { "recurrences" => true })

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: pro_plan.id,
          expected_from_plan_id: free_plan.id,
          reason: "   "
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('role="alert"')
      expect(response.body).to include("Não foi possível alterar o plano")
      expect(response.body).to include("Informe o motivo para continuar. O plano não foi alterado.")
      expect(response.body).to include(%(id="user_plan_id_#{pro_plan.id}"))
      expect(response.body).to include("As personalizações serão removidas")

      regular_user.reload
      expect(regular_user.plan).to eq(free_plan)
      expect(regular_user.active_subscription.plan).to eq(free_plan)
      expect(regular_user.custom_features).to eq({ "recurrences" => true })
      expect(regular_user.plan_change_logs.count).to eq(0)
    end

    it "returns 422 when reason exceeds 500 characters and preserves typed reason" do
      long_reason = "a" * 501

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: pro_plan.id,
          expected_from_plan_id: free_plan.id,
          reason: long_reason
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("O motivo deve ter no máximo 500 caracteres.")
      expect(response.body).to include(long_reason)
      expect(regular_user.reload.plan).to eq(free_plan)
      expect(regular_user.plan_change_logs.count).to eq(0)
    end

    it "returns 422 on concurrent plan change conflict without mutating" do
      Billing::ChangePlanService.call(
        user: regular_user,
        target_plan: pro_plan,
        actor: regular_user,
        source: "self_service"
      )

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: enterprise_plan.id,
          expected_from_plan_id: free_plan.id,
          reason: "Alteração concorrente"
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('role="alert"')
      expect(response.body).to include(I18n.t("admin.users.plan_card.error_banner_conflict_hint"))
      expect(regular_user.reload.plan).to eq(pro_plan)
      expect(regular_user.plan_change_logs.count).to eq(1)
    end

    it "returns 422 without overwriting custom_features when plan changed concurrently to the same target_plan_id" do
      Billing::ChangePlanService.call(
        user: regular_user,
        target_plan: pro_plan,
        actor: regular_user,
        source: "self_service"
      )

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: pro_plan.id,
          expected_from_plan_id: free_plan.id,
          custom_features_enabled: "1",
          features: %w[recurrences],
          reason: "Upgrade concorrente"
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('role="alert"')
      expect(response.body).to include(I18n.t("admin.users.plan_card.error_banner_conflict_hint"))
      regular_user.reload
      expect(regular_user.plan).to eq(pro_plan)
      expect(regular_user.custom_features).to eq({})
      expect(regular_user.custom_features_override?).to be false
      expect(regular_user.plan_change_logs.count).to eq(1)
    end

    it "returns 422 with conflict banner without requiring reason when editing overrides after a concurrent plan change" do
      Billing::ChangePlanService.call(
        user: regular_user,
        target_plan: pro_plan,
        actor: regular_user,
        source: "self_service"
      )

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: free_plan.id,
          expected_from_plan_id: free_plan.id,
          custom_features_enabled: "1",
          features: %w[recurrences],
          reason: ""
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("admin.users.plan_card.error_banner_conflict_hint"))
      expect(response.body).not_to include(I18n.t("admin.users.plan_card.reason_required_inline"))
      regular_user.reload
      expect(regular_user.plan).to eq(pro_plan)
      expect(regular_user.custom_features).to eq({})
      expect(regular_user.plan_change_logs.count).to eq(1)
    end

    it "returns 422 without resetting custom_features when reset_features is submitted with a stale expected_from_plan_id" do
      regular_user.update!(plan: pro_plan, custom_features: { "recurrences" => false })

      patch admin_user_path(regular_user), params: {
        reset_features: "1",
        user: {
          expected_from_plan_id: free_plan.id
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("admin.users.plan_card.error_banner_conflict_hint"))
      expect(regular_user.reload.custom_features).to eq({ "recurrences" => false })
    end

    it "allows enabling custom feature overrides on the same plan without reason" do
      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: free_plan.id,
          custom_features_enabled: "1",
          features: %w[recurrences export_reports]
        }
      }

      expect(response).to redirect_to(admin_user_path(regular_user))
      regular_user.reload
      expect(regular_user.custom_features_override?).to be true
      expect(regular_user.can_use_feature?(:recurrences)).to be true
      expect(regular_user.can_use_feature?(:export_reports)).to be true
      expect(regular_user.can_use_feature?(:advanced_charts)).to be false
      expect(regular_user.plan_change_logs.count).to eq(0)
    end

    it "clears custom feature overrides when custom_features_enabled is 0 on the same plan" do
      regular_user.update!(custom_features: { "recurrences" => true })

      patch admin_user_path(regular_user), params: {
        user: {
          plan_id: free_plan.id,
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

    it "renders unprocessable_content when same-plan user update fails" do
      allow_any_instance_of(User).to receive(:update).and_return(false)

      patch admin_user_path(regular_user), params: {
        user: { plan_id: free_plan.id, custom_features_enabled: "0" }
      }

      expect(response).to have_http_status(:unprocessable_content)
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
