# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Atalhos: ir para a busca com / (US-06)", type: :system do
  let(:user) { create(:user) }

  before do
    %w[Mercado Aluguel Academia].each do |title|
      create(:transaction, :expense, user: user, title: title, occurred_at: Time.current.beginning_of_month + 1.day)
    end

    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click
    expect(page).to have_current_path(root_path)
  end

  def press(*keys)
    page.driver.browser.action.send_keys(*keys).perform
  end

  def search
    find("input[name=query]")
  end

  def state
    page.evaluate_script(<<~JS)
      (() => {
        const e = document.activeElement
        return { name: e.name || e.tagName, value: e.value, start: e.selectionStart, end: e.selectionEnd }
      })()
    JS
  end

  def rows
    all("[data-range-title]").map(&:text)
  end

  # Segura a resposta da busca para dar tempo de digitar antes da troca da lista
  def delay_responses(milliseconds)
    page.execute_script(<<~JS, milliseconds)
      const delay = arguments[0]
      const original = window.fetch
      window.fetch = (...args) => original(...args).then(r => new Promise(done => setTimeout(() => done(r), delay)))
    JS
  end

  def compose(text)
    page.driver.browser.execute_cdp("Input.imeSetComposition",
                                    text: text, selectionStart: text.length, selectionEnd: text.length)
  end

  def type_word_in_composition
    search.click
    compose "Merc"

    expect(page).to have_current_path(/query=Merc/, wait: 5)
    expect(page).to have_css("[data-range-title]", count: 1, wait: 5)
    expect(state).to include("name" => "query", "value" => "Merc", "start" => 4)
  end

  def type_accent_during_reload
    create(:transaction, :expense, user: user, title: "Café", occurred_at: Time.current.beginning_of_month + 1.day)
    delay_responses(600)
    press "/"
    press "C", "a", "f"
    sleep 0.5
    compose "´"
    sleep 1
    page.driver.browser.execute_cdp("Input.insertText", text: "é")

    expect(page).to have_current_path(/query=Caf%C3%A9/, wait: 5)
    expect(page).to have_css("[data-range-title]", text: "Café", wait: 5)
    expect(state).to include("name" => "query", "value" => "Café", "start" => 4)
  end

  it "foca a busca com o texto selecionado, sem digitar a barra" do
    visit root_path(query: "merc")
    press "/"

    expect(state).to eq("name" => "query", "value" => "merc", "start" => 0, "end" => 4)
  end

  it "mantém foco e cursor quando a lista atualiza" do
    press "/"
    press "a"
    expect(page).to have_current_path(/query=a/)
    press "l"
    expect(page).to have_current_path(/query=al/)
    expect(page).to have_css("[data-range-title]", count: 1)
    expect(state).to include("name" => "query", "value" => "al", "start" => 2, "end" => 2)

    press :left, "u"
    expect(page).to have_current_path(/query=aul/)
    expect(state).to include("value" => "aul", "start" => 2)
  end

  it "não perde o que foi digitado enquanto a resposta chegava" do
    delay_responses(800)
    press "/"
    press "a"
    sleep 0.6
    press "l"
    sleep 0.1
    press "u"

    expect(page).to have_current_path(/query=alu/, wait: 5)
    expect(page).to have_css("[data-range-title]", count: 1, wait: 5)
    expect(rows).to eq([ "Aluguel" ])
    expect(state).to include("name" => "query", "value" => "alu", "start" => 3)
  end

  it "não rouba o foco se a pessoa saiu da busca antes da resposta" do
    delay_responses(600)
    press "/"
    press "a", "l"
    sleep 0.5
    press :escape

    expect(page).to have_css("[data-range-title]", count: 1, wait: 5)
    expect(state["name"]).to eq("BODY")
  end

  it "Esc só tira o foco e mantém texto e filtro" do
    press "/"
    press "a", "l"
    expect(page).to have_css("[data-range-title]", count: 1)
    press :escape

    expect(state["name"]).to eq("BODY")
    expect(search.value).to eq("al")
    expect(rows).to eq([ "Aluguel" ])
  end

  # Sem ponteiro, como no celular: o Gboard compõe a palavra inteira até o espaço
  it "filtra enquanto a palavra ainda está em composição no toque" do
    type_word_in_composition
  end

  # Há teclados que encerram a composição sem avisar com compositionend
  it "atualiza a lista mesmo se a composição ficar sem fim" do
    search.click
    execute_script("document.activeElement.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true }))")
    press "'"

    expect(page).to have_current_path(/query=%27/, wait: 5)
    expect(page).to have_css("[data-range-title]", count: 0, wait: 5)
  end

  # Tablet com teclado físico e sem mouse
  it "não corrompe o acento pendente sem mouse" do
    type_accent_during_reload
  end

  { "Esc" => :escape, "Tab" => :tab }.each do |name, key|
    it "não perde a última letra ao sair com #{name} antes da resposta" do
      delay_responses(1000)
      press "/"
      press "a"
      sleep 1.15
      press "l"
      press key

      expect(page).to have_current_path(/query=al/, wait: 5)
      expect(page).to have_css("[data-range-title]", count: 1, wait: 5)
      expect(search.value).to eq("al")
    end
  end

  it "limpar filtros não devolve o texto digitado" do
    press "/"
    press "a", "l"
    expect(page).to have_css("[data-range-title]", count: 1)
    click_link "Limpar filtros"

    expect(page).to have_css("[data-range-title]", count: 3)
    expect(search.value).to eq("")
  end

  it "traz a busca para o meio da tela estreita" do
    page.current_window.resize_to(500, 844)
    page.execute_script(<<~JS)
      const input = document.querySelector("input[name=query]")
      document.body.style.paddingBottom = "900px"
      window.scrollBy(0, input.getBoundingClientRect().bottom - window.innerHeight + 4)
    JS
    press "/"

    offset = page.evaluate_script(<<~JS)
      (() => {
        const box = document.activeElement.getBoundingClientRect()
        return Math.abs(box.top + box.height / 2 - window.innerHeight / 2)
      })()
    JS
    expect(offset).to be < 60
  end

  it "deixa a barra entrar em um campo" do
    search.click
    press "a/"

    expect(search.value).to eq("a/")
  end

  it "não faz nada em outra tela nem com as teclas desligadas" do
    visit recurrences_path
    page.execute_script("document.addEventListener('keydown', e => setTimeout(() => window.blocked = e.defaultPrevented))")
    press "/"
    sleep 0.1
    expect(page.evaluate_script("window.blocked")).to be(false)

    visit root_path
    page.execute_script("document.documentElement.classList.add('shortcuts-off')")
    press "/"
    expect(state["name"]).to eq("BODY")
  end

  context "com mouse" do
    before do
      driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ],
                           options: { name: :chrome_with_mouse } do |options|
        options.add_argument("--no-sandbox") if Process.uid.zero?
        options.add_argument("--disable-dev-shm-usage")
        options.add_argument("--blink-settings=primaryPointerType=4,availablePointerTypes=4," \
                             "primaryHoverType=2,availableHoverTypes=2")
      end
      visit login_path
      fill_in "login", with: user.username
      fill_in "password", with: user.password
      find("input[type=submit]").click
      expect(page).to have_current_path(root_path)
    end

    it "mostra a dica no hover e no foco por Tab, mas não ao usar a tecla" do
      tip = ".ui-search > .ui-key-tip"

      search.hover
      expect(page).to have_css(tip, text: "Buscar")

      find("h1").hover
      press "/"
      expect(page).to have_no_css(tip)

      page.driver.browser.action.key_down(:shift).send_keys(:tab).key_up(:shift).perform
      press :tab
      expect(state["name"]).to eq("query")
      expect(page).to have_css(tip)

      press "a"
      expect(page).to have_no_css(tip)
    end

    it "não corrompe o acento pendente quando a lista atualiza" do
      type_accent_during_reload
    end

    # Alguns celulares se declaram com mouse: a palavra em composição filtra mesmo assim
    it "filtra enquanto a palavra ainda está em composição" do
      type_word_in_composition
    end

    it "mostra a dica ao chegar por Shift+Tab, soltando Tab antes de Shift" do
      search.click
      press :tab
      page.driver.browser.action.key_down(:shift).send_keys(:tab).key_up(:shift).perform

      expect(state["name"]).to eq("query")
      expect(page).to have_css(".ui-search > .ui-key-tip")
    end
  end

  it "lista o atalho na ajuda" do
    press "?"

    expect(page).to have_css("dialog[open] .ui-shortcut-row", text: "Buscar por título")
  end
end
