# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::DashboardController", type: :request do
  let(:regular_user) { create(:user, name: "Regular User", email: "regular@example.com") }
  let(:admin_user) { create(:user, :admin, name: "Admin User", email: "admin@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Access restrictions" do
    it "redirects unauthenticated user to login" do
      get admin_root_path
      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Faça login para continuar.")
    end

    it "redirects regular (non-admin) user to root_path with access denied alert" do
      sign_in(regular_user)

      get admin_root_path
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(flash[:alert]).to eq("Acesso não autorizado. Área restrita a administradores.")
    end
  end

  describe "Authenticated admin access" do
    before do
      sign_in(admin_user)
      create(:transaction, :income, user: regular_user, amount: 5000, title: "Salário")
      create(:transaction, :expense, user: regular_user, amount: 1500, title: "Aluguel")
      create(:recurrence, user: regular_user, active: true, title: "Internet")
    end

    it "renders HTTP 200 with platform metrics, Sidekiq status and subnav" do
      get admin_root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Painel Administrativo")
      expect(response.body).to include("Total de Usuários")
      expect(response.body).to include("Volume Transacionado")
      expect(response.body).to include("Recorrências Ativas")
      expect(response.body).to include("Sidekiq")
      expect(response.body).to include("/admin/sidekiq")
      expect(response.body).to include("Regular User")
      expect(response.body).to include("Salário")
    end
  end
end
