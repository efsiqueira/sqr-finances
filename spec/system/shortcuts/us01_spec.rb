# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Atalhos: ajuda e opção de desligar (US-01)", type: :system do
  # O Chrome headless não declara nenhum ponteiro: simula o mouse de um computador
  MOUSE_SETTINGS = "--blink-settings=primaryPointerType=4,availablePointerTypes=4," \
                   "primaryHoverType=2,availableHoverTypes=2"

  let(:user) { create(:user) }
  let(:mouse) { true }

  before do
    if mouse
      driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ],
                           options: { name: :chrome_with_mouse } do |options|
        options.add_argument("--no-sandbox") if Process.uid.zero?
        options.add_argument("--disable-dev-shm-usage")
        options.add_argument(MOUSE_SETTINGS)
      end
    end

    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click
    expect(page).to have_current_path(root_path)
    expect(page).to have_css("body[data-controller=shortcuts]")
    page.execute_script("localStorage.removeItem('sqr_shortcuts_single_key')")
  end

  def press(*keys)
    page.driver.browser.action.send_keys(*keys).perform
  end

  def focused(script)
    page.evaluate_script("document.activeElement#{script}")
  end

  def have_help
    have_css("dialog.ui-shortcuts-dialog[open]")
  end

  def switch
    find("dialog [role=switch]")
  end

  it "abre com ?, mostra só o que já foi entregue e devolve o foco ao fechar" do
    page.execute_script("document.querySelector('main a[href]').focus()")
    origin = focused(".outerHTML")

    press "?"
    expect(page).to have_help
    expect(focused(".getAttribute('aria-label')")).to eq("Fechar")
    within("dialog") do
      expect(page).to have_css("h2#shortcuts_dialog_title", text: "Atalhos de teclado")
      expect(page).to have_css(".ui-shortcut-row", count: 5)
      expect(page).to have_css("h3", text: /em qualquer tela/i)
    end

    press :escape
    expect(page).not_to have_help
    expect(focused(".outerHTML")).to eq(origin)
  end

  it "mantém o Tab dentro da janela e fecha pelo botão" do
    press "?"
    6.times do
      press :tab
      expect(focused(".closest('dialog') !== null")).to be(true)
    end

    find("dialog button[aria-label=Fechar]").click
    expect(page).not_to have_help
  end

  it "abre pelo item da barra lateral" do
    click_button "Atalhos de teclado"

    expect(page).to have_help
    press :escape
    expect(focused(".textContent")).to include("Atalhos de teclado")
  end

  it "desliga as teclas, persiste ao recarregar e continua acessível pelo menu" do
    press "?"
    expect(switch["aria-checked"]).to eq("true")
    switch.click
    expect(switch["aria-checked"]).to eq("false")
    expect(page).to have_css(".ui-shortcut-off-badge", text: "Desligado", count: 2)
    press :escape

    press "?"
    expect(page).not_to have_help

    visit recurrences_path
    press "?"
    expect(page).not_to have_help

    click_button "Atalhos de teclado"
    expect(switch["aria-checked"]).to eq("false")
    switch.click
    press :escape
    press "?"
    expect(page).to have_help
  end

  it "ignora a tecla em campo de texto, com modificador e com menu aberto" do
    find("input[name=query]").click
    press "?"
    expect(page).not_to have_help

    page.execute_script("document.activeElement.blur()")
    page.driver.browser.action.key_down(:control).send_keys("?").key_up(:control).perform
    expect(page).not_to have_help

    page.execute_script("document.body.insertAdjacentHTML('beforeend', '<div data-dropdown-target=menu id=fake>x</div>')")
    press "?"
    expect(page).not_to have_help
    page.execute_script("document.getElementById('fake').remove()")
    press "?"
    expect(page).to have_help
  end

  it "não mostra a janela aberta ao voltar pelo histórico" do
    visit recurrences_path
    find("aside nav a[href='#{root_path}']").click
    expect(page).to have_current_path(root_path)
    press "?"
    expect(page).to have_help

    page.go_back
    expect(page).to have_current_path(recurrences_path)
    page.go_forward
    expect(page).to have_current_path(root_path)
    expect(page).not_to have_help
  end

  it "abre pelo menu da conta em janela estreita e devolve o foco ao botão do menu" do
    page.current_window.resize_to(600, 800)
    find("header button[aria-haspopup=menu]").click
    within("header") { click_button "Atalhos de teclado" }

    expect(page).to have_help
    press :escape
    expect(page).to have_css("header button[aria-haspopup=menu]:focus")
  ensure
    page.current_window.resize_to(1440, 900)
  end

  context "em aparelho só de toque" do
    let(:mouse) { false }

    it "não mostra a entrada de menu" do
      expect(page).to have_no_button("Atalhos de teclado")
      expect(page).to have_css(".ui-shortcuts-entry", visible: :hidden, minimum: 1)
    end
  end

  it "não corta o rótulo em inglês na barra lateral estreita" do
    page.current_window.resize_to(768, 900)
    visit root_path(locale: "en")
    expect(page).to have_button("Keyboard shortcuts")

    fits = page.evaluate_script(
      "(() => { const l = document.querySelector('aside .ui-shortcuts-entry span'); return l.scrollWidth <= l.clientWidth })()"
    )
    expect(fits).to be(true)
  ensure
    page.current_window.resize_to(1440, 900)
  end

  it "mostra os textos em inglês" do
    visit root_path(locale: "en")
    press "?"

    within("dialog") do
      expect(page).to have_css("h2", text: "Keyboard shortcuts")
      expect(page).to have_css(".ui-shortcut-row", text: "Open this help")
    end
  end
end
