# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::FeatureFlagsController", type: :request do
  let(:admin_user) { create(:user, :admin, name: "Admin Chief", email: "chief@example.com") }
  let(:regular_user) { create(:user, name: "Regular Joe", email: "joe@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  after do
    FeatureFlags.all.each { |f| FeatureFlags.remove(f.name) }
  end

  describe "Access restrictions" do
    it "returns 404 not found for unauthenticated requests" do
      get admin_feature_flags_path
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 not found for non-admin users" do
      sign_in(regular_user)

      get admin_feature_flags_path
      expect(response).to have_http_status(:not_found)
    end

    it "redirects /admin/features to /admin/feature_flags for admins" do
      sign_in(admin_user)

      get admin_features_path
      expect(response).to redirect_to("/admin/feature_flags")
    end
  end

  describe "GET /admin/feature_flags" do
    before do
      sign_in(admin_user)
      FeatureFlags.add(:feature_alpha)
      FeatureFlags.enable(:feature_beta)
      FeatureFlags.enable_actor(:feature_gamma, regular_user)
    end

    it "renders the feature flags dashboard with metrics and subnav link" do
      get admin_feature_flags_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("feature_alpha")
      expect(response.body).to include("feature_beta")
      expect(response.body).to include("feature_gamma")
      expect(response.body).to include(I18n.t("admin.header.feature_flags"))
    end

    it "filters flags by search query" do
      get admin_feature_flags_path, params: { q: "alpha" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("feature_alpha")
      expect(response.body).not_to include("feature_beta")
    end

    it "filters flags by status enabled" do
      get admin_feature_flags_path, params: { status: "enabled" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("feature_beta")
      expect(response.body).not_to include("feature_alpha")
    end

    it "filters flags by status conditional" do
      get admin_feature_flags_path, params: { status: "conditional" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("feature_gamma")
      expect(response.body).not_to include("feature_alpha")
    end

    it "filters flags by status disabled" do
      get admin_feature_flags_path, params: { status: "disabled" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("feature_alpha")
      expect(response.body).not_to include("feature_beta")
    end
  end

  describe "POST /admin/feature_flags" do
    before { sign_in(admin_user) }

    it "creates a new feature flag with normalized key" do
      expect do
        post admin_feature_flags_path, params: { key: "New-Special-Feature" }
      end.to change { Flipper.exist?("new_special_feature") }.from(false).to(true)

      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include("new_special_feature")
    end

    it "rejects blank key with alert" do
      post admin_feature_flags_path, params: { key: "" }

      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:alert]).to eq(I18n.t("flash.admin.feature_flags.key_required"))
    end

    it "prevents duplicate feature keys" do
      FeatureFlags.add(:duplicate_flag)

      post admin_feature_flags_path, params: { key: "duplicate_flag" }

      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:alert]).to include("já existe").or include("already exists")
    end
  end

  describe "DELETE /admin/feature_flags/:id" do
    before do
      sign_in(admin_user)
      FeatureFlags.add(:to_be_deleted)
    end

    it "removes the feature flag" do
      expect do
        delete admin_feature_flag_path("to_be_deleted")
      end.to change { Flipper.exist?("to_be_deleted") }.from(true).to(false)

      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include("removida com sucesso").or include("removed successfully")
    end
  end

  describe "PATCH /admin/feature_flags/:id/toggle_global" do
    before do
      sign_in(admin_user)
      FeatureFlags.add(:toggle_flag)
    end

    it "enables an off feature flag globally" do
      patch toggle_global_admin_feature_flag_path("toggle_flag")

      expect(FeatureFlags.feature(:toggle_flag).on?).to be true
      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include("habilitada globalmente").or include("enabled globally")
    end

    it "disables an on feature flag globally" do
      FeatureFlags.enable(:toggle_flag)

      patch toggle_global_admin_feature_flag_path("toggle_flag")

      expect(FeatureFlags.feature(:toggle_flag).off?).to be true
      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include("desabilitada globalmente").or include("disabled globally")
    end
  end

  describe "PATCH /admin/feature_flags/:id/update_percentage" do
    before do
      sign_in(admin_user)
      FeatureFlags.add(:percent_flag)
    end

    it "updates percentage of actors" do
      patch update_percentage_admin_feature_flag_path("percent_flag"), params: { percentage: 25 }

      expect(FeatureFlags.feature(:percent_flag).percentage_of_actors_value).to eq(25)
      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include("25%")
    end

    it "clears percentage when set to 0" do
      FeatureFlags.enable_percentage_of_actors(:percent_flag, 30)

      patch update_percentage_admin_feature_flag_path("percent_flag"), params: { percentage: 0 }

      expect(FeatureFlags.feature(:percent_flag).percentage_of_actors_value).to eq(0)
      expect(response).to redirect_to(admin_feature_flags_path)
    end
  end

  describe "POST /admin/feature_flags/:id/add_actor and DELETE remove_actor" do
    before do
      sign_in(admin_user)
      FeatureFlags.add(:actor_test_flag)
    end

    it "enables flag for selected user actor" do
      post add_actor_admin_feature_flag_path("actor_test_flag"), params: { user_id: regular_user.id }

      expect(FeatureFlags.enabled?(:actor_test_flag, regular_user)).to be true
      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include(regular_user.name)
    end

    it "removes user actor from flag" do
      FeatureFlags.enable_actor(:actor_test_flag, regular_user)

      delete remove_actor_admin_feature_flag_path("actor_test_flag"), params: { user_id: regular_user.id }

      expect(FeatureFlags.enabled?(:actor_test_flag, regular_user)).to be false
      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:notice]).to include(regular_user.name)
    end

    it "handles missing user" do
      post add_actor_admin_feature_flag_path("actor_test_flag"), params: { user_id: 999_999 }

      expect(response).to redirect_to(admin_feature_flags_path)
      follow_redirect!
      expect(flash[:alert]).to eq(I18n.t("flash.admin.feature_flags.user_not_found"))
    end
  end
end
