# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Authentication and Tenant Isolation", type: :request do
  describe "GET /signup (RegistrationsController)" do
    it "renders the signup page with the theme toggle button" do
      get signup_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-controller="theme"')
      expect(response.body).to include('data-action="click->theme#toggle"')
    end

    it "displays the password policy hint according to the environment" do
      get signup_path
      expect(response.body).to include("A senha deve conter no mínimo 8 caracteres (ambiente local).")

      allow(Rails.env).to receive(:production?).and_return(true)
      get signup_path
      expect(response.body).to include("A senha deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial.")
    end

    it "translates the password policy hint into English when locale is en" do
      post change_locale_path(locale: "en")
      get signup_path
      expect(response.body).to include("Password must contain at least 8 characters (local environment).")

      allow(Rails.env).to receive(:production?).and_return(true)
      get signup_path
      expect(response.body).to include("Password must contain at least 10 characters, at least one uppercase letter and one special character.")
    end

    context "when already authenticated" do
      let(:user) { create(:user) }

      before do
        post login_path, params: { login: user.email, password: "SecretPass123!" }
      end

      it "redirects GET /signup to root_path" do
        get signup_path
        expect(response).to redirect_to(root_path)
      end

      it "redirects POST /signup to root_path" do
        post signup_path, params: { user: { name: "Test" } }
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "GET /login (SessionsController)" do
    it "renders the login page with the theme toggle button" do
      get login_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-controller="theme"')
      expect(response.body).to include('data-action="click->theme#toggle"')
    end

    context "when already authenticated" do
      let(:user) { create(:user) }

      before do
        post login_path, params: { login: user.email, password: "SecretPass123!" }
      end

      it "redirects GET /login to root_path" do
        get login_path
        expect(response).to redirect_to(root_path)
      end

      it "redirects POST /login to root_path" do
        post login_path, params: { login: user.email, password: "SecretPass123!" }
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "POST /signup (RegistrationsController)" do
    let(:valid_params) do
      {
        user: {
          name: "Ada Lovelace",
          username: "adalovelace",
          email: "ada@example.com",
          password: "SecurePassword123!",
          password_confirmation: "SecurePassword123!"
        }
      }
    end

    let(:invalid_params) do
      {
        user: {
          name: "",
          username: "invalid user!",
          email: "not-an-email",
          password: "short",
          password_confirmation: "mismatch"
        }
      }
    end

    it "creates a new user, initiates session, and redirects to root" do
      expect {
        post signup_path, params: valid_params
      }.to change(User, :count).by(1)

      created_user = User.find_by(email: "ada@example.com")
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Conta criada com sucesso.")
      expect(session[:user_id]).to eq(created_user.id)
    end

    it "renders new with 422 Unprocessable Entity on validation failure" do
      expect {
        post signup_path, params: invalid_params
      }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(session[:user_id]).to be_nil
    end

    context "when testing password policies in different environments" do
      it "allows 8-character simple password in local/development environment" do
        local_params = {
          user: {
            name: "Local Dev",
            username: "local_dev",
            email: "local@example.com",
            password: "simplepassword",
            password_confirmation: "simplepassword"
          }
        }

        expect {
          post signup_path, params: local_params
        }.to change(User, :count).by(1)
        expect(response).to redirect_to(root_path)
      end

      it "enforces strong password policy in production environment" do
        allow(Rails.env).to receive(:production?).and_return(true)

        weak_params = {
          user: {
            name: "Prod User",
            username: "prod_user",
            email: "prod@example.com",
            password: "weakpassword",
            password_confirmation: "weakpassword"
          }
        }

        expect {
          post signup_path, params: weak_params
        }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include(
          "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial"
        )

        post change_locale_path(locale: "en")
        post signup_path, params: weak_params
        expect(response.body).to include(
          "must contain at least 10 characters, at least one uppercase letter and one special character"
        )
      end
    end
  end

  describe "POST /login (SessionsController)" do
    let!(:user) do
      create(:user, username: "validuser", email: "user@example.com", password: "Password123!", password_confirmation: "Password123!")
    end

    it "authenticates successfully using email and tracks telemetry" do
      allow(TelemetryService).to receive(:capture).and_call_original
      expect(TelemetryService).to receive(:identify).with(user)
      expect(TelemetryService).to receive(:capture).with("user_logged_in", { auth_method: "password" }, user: user)

      post login_path, params: { login: "user@example.com", password: "Password123!" }

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Login realizado com sucesso.")
      expect(session[:user_id]).to eq(user.id)
    end

    it "authenticates successfully using username (case-insensitive)" do
      post login_path, params: { login: "ValidUser", password: "Password123!" }

      expect(response).to redirect_to(root_path)
      expect(session[:user_id]).to eq(user.id)
    end

    it "fails authentication with invalid password and returns 422 Unprocessable Entity without telemetry" do
      expect(TelemetryService).not_to receive(:identify)
      expect(TelemetryService).not_to receive(:capture)

      post login_path, params: { login: user.email, password: "WrongPassword" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Credenciais inválidas.")
      expect(session[:user_id]).to be_nil
    end

    it "fails authentication with non-existent login" do
      post login_path, params: { login: "nonexistent@example.com", password: "Password123!" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Credenciais inválidas.")
      expect(session[:user_id]).to be_nil
    end
  end

  describe "DELETE /logout (SessionsController)" do
    let!(:user) { create(:user) }

    before do
      post login_path, params: { login: user.email, password: user.password }
      expect(session[:user_id]).to eq(user.id)
    end

    it "clears the session and redirects to login tracking logout telemetry" do
      expect(TelemetryService).to receive(:capture).with("user_logged_out", {}, user: user)

      delete logout_path

      expect(response).to redirect_to(login_path)
      expect(session[:user_id]).to be_nil
    end
  end

  describe "Tenant Isolation and Current.user scoping (RF-002)" do
    before(:all) do
      class TestProtectedController < ApplicationController
        def show
          render json: { current_user_id: Current.user&.id }
        end

        def scoped_resource
          target_user_id = params[:id].to_i
          # Simulate scoped lookup: User.where(id: Current.user.id).find(params[:id])
          raise ActiveRecord::RecordNotFound, "Record not found in tenant scope" unless Current.user.id == target_user_id

          head :ok
        end
      end
    end

    before do
      Rails.application.routes.draw do
        get    "login",  to: "sessions#new",     as: :login
        post   "login",  to: "sessions#create"
        delete "logout", to: "sessions#destroy", as: :logout
        get    "signup", to: "registrations#new",    as: :signup
        post   "signup", to: "registrations#create"
        get    "up",     to: "rails/health#show", as: :rails_health_check
        root   "sessions#new"

        get "test_protected", to: "test_protected#show"
        get "test_scoped_resource/:id", to: "test_protected#scoped_resource"
      end
    end

    after do
      Rails.application.reload_routes!
    end

    let!(:user_a) { create(:user) }
    let!(:user_b) { create(:user) }

    context "when unauthenticated" do
      it "redirects to login path" do
        get "/test_protected"

        expect(response).to redirect_to(login_path)
        follow_redirect!
        expect(response.body).to include("Faça login para continuar.")
      end
    end

    context "when authenticated" do
      before do
        post login_path, params: { login: user_a.email, password: user_a.password }
        expect(session[:user_id]).to eq(user_a.id)
      end

      it "hydrates Current.user with the authenticated user" do
        get "/test_protected"

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json["current_user_id"]).to eq(user_a.id)
      end

      it "allows access to own scoped resource" do
        get "/test_scoped_resource/#{user_a.id}"

        expect(response).to have_http_status(:ok)
      end

      it "returns HTTP 404 Not Found when attempting to access another tenant's resource (RF-002)" do
        get "/test_scoped_resource/#{user_b.id}"

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
