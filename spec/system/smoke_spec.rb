# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Smoke de tela", type: :system do
  let(:user) { create(:user) }

  it "faz login e abre o Dashboard com o JavaScript carregado" do
    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click

    expect(page).to have_current_path(root_path)
    expect(page).to have_css("main h1")
    expect(page.evaluate_script("typeof window.Stimulus")).to eq("object")
  end
end
