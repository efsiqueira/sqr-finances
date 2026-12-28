# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Atalhos: limpar a seleção com Esc (US-03)", type: :system do
  let(:user) { create(:user) }
  let!(:transactions) do
    (1..3).map do |row|
      create(:transaction, :expense, user: user, title: "Item #{row}",
                                     occurred_at: Time.current.beginning_of_month + (4 - row).days)
    end
  end

  before do
    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click
    expect(page).to have_current_path(root_path)
    box(2).click
    box(3).click
  end

  def box(row)
    find("input[aria-label='Selecionar Item #{row}']")
  end

  def row_element(row)
    find("##{ActionView::RecordIdentifier.dom_id(transactions[row - 1])}")
  end

  def escape
    page.driver.browser.action.send_keys(:escape).perform
  end

  # O Esc segurado chega como novos keydown com repeat
  def held_escape
    execute_script("document.activeElement.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', repeat: true, bubbles: true, cancelable: true }))")
  end

  def have_selection
    have_css("[data-bulk-selection-target=count]", text: "2 selecionados")
  end

  def expect_cleared
    expect(page).to have_no_css("[data-bulk-selection-target=dock]")
    expect(page).to have_no_css("#transactions_table_body input:checked")
  end

  def expect_kept
    expect(page).to have_css("#transactions_table_body input:checked", count: 2)
    expect(page).to have_selection
  end

  def focused(script = "getAttribute('aria-label')")
    page.evaluate_script("document.activeElement.#{script}")
  end

  def announcement
    find("[data-bulk-selection-target=announcer]", visible: :all).text(:all)
  end

  def fab_hidden
    page.evaluate_script("document.querySelector('.fab-bottom-offset[data-drawer-trigger-target-id-value]').getAttribute('aria-hidden')")
  end

  def open_drawer
    row_element(1).find("a[aria-label='Editar']").click
    expect(page).to have_css("#transaction_drawer_container[aria-hidden=false]")
    expect(page).to have_field("transaction[title]", with: "Item 1")
  end

  def have_closed_drawer
    have_css("#transaction_drawer_container[aria-hidden=true]", visible: :all)
  end

  it "desmarca tudo, devolve o botão flutuante e anuncia" do
    expect(fab_hidden).to eq("true")

    escape

    expect_cleared
    expect(fab_hidden).to eq("false")
    expect(announcement).to eq("Seleção limpa")
  end

  it "anuncia de novo na limpeza seguinte" do
    escape
    box(1).click
    expect(announcement).to eq("")

    escape
    expect(announcement).to eq("Seleção limpa")
  end

  it "leva o foco que estava na barra à primeira linha que estava marcada" do
    find("#bulk_transaction_type_select").send_keys(:escape)

    expect_cleared
    expect(focused).to eq("Selecionar Item 2")
  end

  it "fecha só o painel no primeiro Esc e limpa no segundo" do
    open_drawer

    escape
    expect(page).to have_closed_drawer
    expect_kept

    escape
    expect_cleared
  end

  it "fecha calendário, painel e seleção, um por vez" do
    open_drawer
    find("#transaction_drawer_container input.flatpickr-input + input").click
    expect(page).to have_css(".flatpickr-calendar.open")

    escape
    expect(page).to have_no_css(".flatpickr-calendar.open")
    expect(page).to have_css("#transaction_drawer_container[aria-hidden=false]")
    expect_kept

    escape
    expect(page).to have_closed_drawer
    expect_kept

    escape
    expect_cleared
  end

  it "fecha calendário, período personalizado e seleção, um por vez" do
    click_button "Personalizado"
    find("[data-dropdown-target=menu] input.flatpickr-input + input", match: :first).click
    expect(page).to have_css(".flatpickr-calendar.open")

    escape
    expect(page).to have_no_css(".flatpickr-calendar.open")
    expect(page).to have_css("[data-dropdown-target=menu] input.flatpickr-input + input")
    expect_kept

    escape
    expect(page).to have_no_css("[data-dropdown-target=menu] input.flatpickr-input + input")
    expect_kept

    escape
    expect_cleared
  end

  it "segurar Esc com o calendário aberto não fecha o painel" do
    open_drawer
    find("#transaction_drawer_container input.flatpickr-input + input").click
    expect(page).to have_css(".flatpickr-calendar.open")

    escape
    3.times { held_escape }

    expect(page).to have_no_css(".flatpickr-calendar.open")
    expect(page).to have_css("#transaction_drawer_container[aria-hidden=false]")
    expect_kept
  end

  it "segurar Esc com o calendário aberto não fecha o período personalizado" do
    click_button "Personalizado"
    find("[data-dropdown-target=menu] input.flatpickr-input + input", match: :first).click
    expect(page).to have_css(".flatpickr-calendar.open")

    escape
    3.times { held_escape }

    expect(page).to have_no_css(".flatpickr-calendar.open")
    expect(page).to have_css("[data-dropdown-target=menu] input.flatpickr-input + input")
    expect_kept
  end

  it "segurar Esc com a lista aberta não fecha o painel" do
    create(:recurrence, user: user)
    visit recurrences_path
    find("a[aria-label='Editar']", match: :first).click
    find("#recurrence_drawer_container [data-custom-select-target=button]").click
    expect(page).to have_css("[data-custom-select-target=menu]")

    escape
    3.times { held_escape }

    expect(page).to have_no_css("[data-custom-select-target=menu]")
    expect(page).to have_css("#recurrence_drawer_container[aria-hidden=false]")
  end

  it "fecha só a lista de dentro do painel antes do painel" do
    create(:recurrence, user: user)
    visit recurrences_path
    find("a[aria-label='Editar']", match: :first).click
    trigger = find("#recurrence_drawer_container [data-custom-select-target=button]")
    trigger.click
    expect(page).to have_css("[data-custom-select-target=menu]")

    escape
    expect(page).to have_no_css("[data-custom-select-target=menu]")
    expect(page).to have_css("#recurrence_drawer_container[aria-hidden=false]")
    expect(focused("dataset.customSelectTarget")).to eq("button")

    escape
    expect(page).to have_css("#recurrence_drawer_container[aria-hidden=true]", visible: :all)
  end

  it "fecha o menu de tipo da linha e devolve o foco ao botão" do
    row_element(1).find("[data-inline-badge-target=button]", match: :first).click
    expect(page).to have_css("[data-inline-badge-target=menu]")

    escape
    expect(page).to have_no_css("[data-inline-badge-target=menu]")
    expect(focused("dataset.inlineBadgeTarget")).to eq("button")
    expect_kept

    escape
    expect_cleared
  end

  it "fecha a ajuda sem perder a seleção" do
    page.driver.browser.action.send_keys("?").perform
    expect(page).to have_css("dialog[open]")

    escape
    expect(page).to have_no_css("dialog[open]")
    expect_kept
  end

  it "cancela a edição do título sem perder a seleção" do
    row_element(1).find("[data-range-title]").click

    escape
    expect(page).to have_no_field("transaction[title]", with: "Item 1")
    expect_kept
  end

  it "só tira o foco da busca, sem perder a seleção" do
    find("input[name=query]").click

    escape
    expect(focused("name")).not_to eq("query")
    expect_kept

    escape
    expect_cleared
  end

  it "ignora o Esc que cancela uma composição" do
    execute_script("document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', isComposing: true, bubbles: true }))")

    expect_kept
  end

  it "lista o atalho na ajuda" do
    escape
    page.driver.browser.action.send_keys("?").perform

    expect(find(".ui-shortcut-row", text: "Limpar seleção")).to have_css("kbd", text: "Esc")
  end
end
