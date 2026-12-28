# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Atalhos: intervalo com Shift (US-02)", type: :system do
  let(:user) { create(:user) }
  # Dia 1 é a linha 1: a lista mostra do mais recente ao mais antigo
  let!(:transactions) do
    (1..8).map do |row|
      create(:transaction, :expense, user: user, title: "Item #{row}", amount: row * 10,
                                     occurred_at: Time.current.beginning_of_month + (9 - row).days)
    end
  end

  before do
    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click
    expect(page).to have_current_path(root_path)
  end

  def box(row)
    find("input[aria-label='Selecionar Item #{row}']")
  end

  def row_element(row)
    find("##{ActionView::RecordIdentifier.dom_id(transactions[row - 1])}")
  end

  def title(row)
    row_element(row).find("[data-range-title]")
  end

  def checked_rows
    (1..8).select { |row| box(row).checked? }
  end

  def shift_click(element)
    # Centraliza para a barra de ações flutuante não cobrir o alvo
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", element.native)
    page.driver.browser.action.key_down(:shift).click(element.native).key_up(:shift).perform
  end

  def shift_space
    page.driver.browser.action.key_down(:shift).send_keys(:space).key_up(:shift).perform
  end

  def focused_label
    page.evaluate_script("document.activeElement.getAttribute('aria-label')")
  end

  def announcement
    find("[data-bulk-selection-target=announcer]", visible: :all).text(:all)
  end

  def have_count(number)
    have_css("[data-bulk-selection-target=count]", text: /\A#{number} selecionad/)
  end

  it "marca da linha 2 à 6 com contador, total e anúncio" do
    box(2).click
    shift_click(box(6))

    expect(checked_rows).to eq([ 2, 3, 4, 5, 6 ])
    expect(page).to have_count(5)
    expect(page).to have_css("[data-bulk-selection-target=total]", text: "- R$ 200,00")
    expect(announcement).to eq("5 selecionadas, total menos R$ 200,00")
    expect(focused_label).to eq("Selecionar Item 6")
  end

  it "mostra o anel de foco duplo na linha e no selecionar todos" do
    ring = lambda do
      page.evaluate_script("(() => { const s = getComputedStyle(document.activeElement); return [s.outlineStyle, s.boxShadow] })()")
    end

    box(2).click
    shift_click(box(4))
    outline, shadow = ring.call
    expect(outline).to eq("solid")
    expect(shadow).to include("0px 0px 0px 2px", "0px 0px 0px 4px")

    select_all = find("input[aria-label='Selecionar todas as movimentações']")
    page.execute_script("arguments[0].focus({ focusVisible: true })", select_all.native)
    outline, shadow = ring.call
    expect(outline).to eq("solid")
    expect(shadow).to include("0px 0px 0px 2px", "0px 0px 0px 4px")
  end

  it "vale na área livre e no título, sem editar nem selecionar texto" do
    box(2).click
    shift_click(title(6))

    expect(checked_rows).to eq([ 2, 3, 4, 5, 6 ])
    expect(page).to have_no_field("transaction[title]")
    expect(page.evaluate_script("window.getSelection().toString()")).to eq("")

    shift_click(row_element(8).all("[role=cell]")[1])
    expect(checked_rows).to eq([ 2, 3, 4, 5, 6, 7, 8 ])
    expect(page.evaluate_script("window.getSelection().toString()")).to eq("")
  end

  it "desmarca o intervalo entre o último item e uma caixa marcada" do
    box(2).click
    shift_click(box(6))
    shift_click(box(4))

    expect(checked_rows).to eq([ 2, 3 ])
    expect(page).to have_count(2)
  end

  it "segue a mesma regra com Shift + Espaço" do
    box(2).click
    page.execute_script("arguments[0].focus()", box(5).native)
    shift_space
    expect(checked_rows).to eq([ 2, 3, 4, 5 ])

    shift_space
    expect(checked_rows).to eq([ 2, 3, 4 ])
  end

  it "muda só a linha clicada quando não há ponto de partida" do
    shift_click(box(4))
    expect(checked_rows).to eq([ 4 ])
  end

  it "ignora o ponto de partida depois de selecionar todos e de limpar" do
    box(2).click
    select_all = find("input[aria-label='Selecionar todas as movimentações']")
    select_all.click
    shift_click(box(5))
    expect(checked_rows).to eq([ 1, 2, 3, 4, 6, 7, 8 ])

    box(3).click
    find("button[aria-label='Limpar seleção']").click
    shift_click(box(6))
    expect(checked_rows).to eq([ 6 ])
  end

  it "ignora o ponto de partida depois de mudar a ordenação" do
    box(2).click
    # Troca a ordem pelo próprio filtro: a lista é recriada sem recarregar a página
    page.execute_script(<<~JS)
      const sort = document.getElementById('filter_sort')
      sort.value = 'date_asc'
      sort.dispatchEvent(new Event('change', { bubbles: true }))
    JS
    expect(page).to have_css("#transactions_table_body > :first-child input[aria-label='Selecionar Item 8']")
    shift_click(box(5))
    expect(checked_rows).to eq([ 5 ])
  end

  it "atravessa os cabeçalhos da lista agrupada por dia" do
    visit root_path(group_by: "day")
    box(2).click
    shift_click(box(6))

    expect(checked_rows).to eq([ 2, 3, 4, 5, 6 ])
  end

  it "não muda itens fora do intervalo nem o comportamento de Tipo e Pagamento" do
    box(8).click
    box(2).click
    shift_click(box(4))
    expect(checked_rows).to eq([ 2, 3, 4, 8 ])

    shift_click(row_element(6).all("button[aria-haspopup=true]").first)
    expect(row_element(6)).to have_button("Entrada")
    expect(checked_rows).to eq([ 2, 3, 4, 8 ])
  end

  it "mantém o clique no título editando" do
    title(3).click

    expect(page).to have_field("transaction[title]", with: "Item 3")
    expect(checked_rows).to be_empty
  end

  it "lista o intervalo na ajuda em pt-BR e en" do
    page.find("body").send_keys("?")
    expect(page).to have_css("[data-shortcut-group=dashboard] .ui-shortcut-row", text: "Selecionar intervalo")
    expect(page).to have_css("[data-shortcut-group=dashboard] .ui-shortcut-row", text: "Espaço")

    visit root_path(locale: "en")
    page.find("body").send_keys("?")
    expect(page).to have_css("[data-shortcut-group=dashboard] .ui-shortcut-row", text: "Range with the keyboard")
  end
end
