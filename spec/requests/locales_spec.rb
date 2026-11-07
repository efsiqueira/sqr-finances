# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Internationalization (i18n) and Locale Switcher", type: :request do
  describe "Unauthenticated user locale switching" do
    it "renders the login page in default locale (pt-BR) with language flags" do
      get login_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Entrar no Sqr")
      expect(response.body).to include("E-mail ou Nome de usuário")
      expect(response.body).to include("Cadastre-se gratuitamente")
      expect(response.body).to include("PT")
      expect(response.body).to include("EN")
      expect(response.body).to include('title="Português (Brasil) 🇧🇷"')
      expect(response.body).to include('title="English (US) 🇺🇸"')
    end

    it "switches language to English via POST /locale/en and redirects back" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => login_url }

      expect(response).to redirect_to(login_url)
      expect(session[:locale]).to eq("en")
      expect(cookies[:locale]).to eq("en")

      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign in to Sqr")
      expect(response.body).to include("Email or Username")
      expect(response.body).to include("Sign up for free")
    end

    it "persists English locale across unauthenticated navigation (e.g. to signup)" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => login_url }
      follow_redirect!

      get signup_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Create Account on Sqr")
      expect(response.body).to include("Full Name")
      expect(response.body).to include("Already have an account?")
      expect(response.body).to include("Sign in")
    end

    it "switches back to Portuguese (pt-BR)" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => login_url }
      expect(session[:locale]).to eq("en")

      post change_locale_path(locale: "pt-BR"), headers: { "HTTP_REFERER" => login_url }
      expect(response).to redirect_to(login_url)
      expect(session[:locale]).to eq("pt-BR")
      expect(cookies[:locale]).to eq("pt-BR")

      follow_redirect!
      expect(response.body).to include("Entrar no Sqr")
      expect(response.body).to include("Cadastre-se gratuitamente")
    end

    it "switches locale via params[:locale] and persists in session/cookies" do
      get login_path, params: { locale: "en" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign in to Sqr")
      expect(session[:locale]).to eq("en")
      expect(cookies[:locale]).to eq("en")

      get login_path
      expect(response.body).to include("Sign in to Sqr")
    end

    it "gracefully ignores invalid locales and falls back to default" do
      post change_locale_path(locale: "invalid_loc"), headers: { "HTTP_REFERER" => login_url }

      expect(response).to redirect_to(login_url)
      follow_redirect!
      expect(response.body).to include("Entrar no Sqr")
    end
  end

  describe "Authenticated user locale switching" do
    let(:user) { create(:user) }

    before do
      post login_path, params: { login: user.email, password: user.password }
      follow_redirect!
    end

    it "shows flags in authenticated header and renders Portuguese by default" do
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Dashboard")
      expect(response.body).to include("Recorrências")
      expect(response.body).to include("Saldo Acumulado")
      expect(response.body).to include("Total Entradas")
      expect(response.body).to include("Total Saídas")
      expect(response.body).to include("PT")
      expect(response.body).to include("EN")
      expect(response.body).to include("R$ ")
    end

    it "switches to English and renders dashboard metrics, forms and currency in USD" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => dashboard_url }

      expect(response).to redirect_to(dashboard_url)
      expect(session[:locale]).to eq("en")
      expect(cookies[:locale]).to eq("en")

      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Dashboard")
      expect(response.body).to include("Recurrences")
      expect(response.body).to include("Accumulated Balance")
      expect(response.body).to include("Total Income")
      expect(response.body).to include("Total Expenses")
      expect(response.body).to include("New Transaction")
      expect(response.body).to include("$ ")
    end

    it "renders recurrences page in English when switched" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => recurrences_url }
      follow_redirect!

      get recurrences_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Recurrence Rules")
      expect(response.body).to include("New Recurrence Rule")
      expect(response.body).to include("Registered Recurrences")
    end

    it "preserves user selected locale after logout and return to login" do
      post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => dashboard_url }
      expect(session[:locale]).to eq("en")

      delete logout_path
      expect(response).to redirect_to(login_path)

      follow_redirect!
      expect(response.body).to include("Sign in to Sqr")
      expect(response.body).to include("Email or Username")
    end
  end
end
