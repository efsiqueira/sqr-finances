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

    it "lists all users by default" do
      get admin_users_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Admin Boss")
      expect(response.body).to include("Carlos Silva")
      expect(response.body).to include("Second Admin")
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
