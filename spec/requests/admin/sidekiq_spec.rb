# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sidekiq Web UI routing constraints", type: :request do
  let(:admin_user) { create(:user, :admin) }
  let(:regular_user) { create(:user) }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  it "returns 404 not found for unauthenticated users" do
    get "/admin/sidekiq"
    expect(response).to have_http_status(:not_found)
  end

  it "returns 404 not found for regular (non-admin) users" do
    sign_in(regular_user)
    get "/admin/sidekiq"
    expect(response).to have_http_status(:not_found)
  end

  it "allows authenticated admin users through the constraint" do
    sign_in(admin_user)
    get "/admin/sidekiq"
    # Sidekiq::Web mounts and returns 200 or 302
    expect(response.status).to be_in([ 200, 302 ])
  end
end
