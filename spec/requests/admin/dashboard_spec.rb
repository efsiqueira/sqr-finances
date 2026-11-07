# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::DashboardController", type: :request do
  let(:regular_user) { create(:user, name: "Regular User", email: "regular@example.com") }
  let(:admin_user) { create(:user, :admin, name: "Admin User", email: "admin@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Access restrictions" do
    it "returns 404 not found for unauthenticated user" do
      get "/admin"
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 not found for regular (non-admin) user" do
      sign_in(regular_user)

      get "/admin"
      expect(response).to have_http_status(:not_found)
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
      expect(response.body).to include("Sidekiq Web ↗")
      expect(response.body).not_to include("&nearr;")
      expect(response.body).not_to include("&amp;nearr;")
      expect(response.body).to include("/admin/sidekiq")
      expect(response.body).to include("Regular User")
      expect(response.body).to include("Salário")
    end

    it "renders admin dashboard in English when locale is en" do
      post change_locale_path(locale: "en")
      get admin_root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Admin Panel")
      expect(response.body).to include("Total Users")
      expect(response.body).to include("Transacted Volume")
      expect(response.body).to include("Sidekiq Web ↗")
      expect(response.body).not_to include("&nearr;")
    end
  end
end
