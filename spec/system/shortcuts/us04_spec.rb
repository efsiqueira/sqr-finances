# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Atalhos: renomear o título pelo teclado (US-04)", type: :system do
  let(:user) { create(:user) }
  let(:error_message) { "Não foi possível salvar o título. Nada mudou." }
  # Dia 1 é a linha 1: a lista mostra do mais recente ao mais antigo
  let!(:transactions) do
    (1..3).map do |row|
      create(:transaction, :expense, user: user, title: "Item #{row}", amount: row * 10,
                                     occurred_at: Time.current.beginning_of_month + (4 - row).days)
    end
  end

  before do
    visit login_path
    fill_in "login", with: user.username
    fill_in "password", with: user.password
    find("input[type=submit]").click
    expect(page).to have_current_path(root_path)
  end

  def row_element(row)
    find("##{ActionView::RecordIdentifier.dom_id(transactions[row - 1])}")
  end

  def title(name)
    find("button[aria-label='Editar título #{name}']")
  end

  def box(name)
    find("input[aria-label='Selecionar #{name}']")
  end

  def focus_element(element)
    page.execute_script("arguments[0].focus()", element.native)
  end

  def press(*keys)
    page.driver.browser.action.send_keys(*keys).perform
  end

  def focused_label
    page.evaluate_script("document.activeElement.getAttribute('aria-label')")
  end

  def have_focus_on(name)
    have_css("button[aria-label='Editar título #{name}']:focus")
  end

  def field
    find("input[data-inline-edit-target=input]:focus")
  end

  def open_editor(name)
    focus_element(title(name))
    press :enter
    field
  end

  def saved_title(row)
    transactions[row - 1].reload.title
  end

  # Conta os envios do formulário, para provar que nada saiu
  def count_submissions
    page.execute_script("window.sent = 0; document.addEventListener('turbo:submit-start', () => window.sent++)")
  end

  def submissions
    page.evaluate_script("window.sent")
  end

  def compose_key(key)
    page.execute_script(<<~JS, key)
      document.activeElement.dispatchEvent(new KeyboardEvent("keydown", { key: arguments[0], isComposing: true, bubbles: true, cancelable: true }))
    JS
  end

  it "alcança o título com Tab, anunciado como botão de editar com o nome do item" do
    focus_element(box("Item 1"))
    press :tab

    expect(focused_label).to eq("Editar título Item 1")
    expect(page.evaluate_script("document.activeElement.tagName")).to eq("BUTTON")
    expect(page.evaluate_script("getComputedStyle(document.activeElement).boxShadow")).not_to eq("none")
    # O lápis aparece também no foco, não só no mouse (espera a transição)
    expect(page).to have_css("button:focus svg") { |icon| icon.style("opacity")["opacity"] == "1" }
  end

  # DQA-09 e DQA-10: o anel (4px) não encosta na caixa e o campo não pula
  [ 320, 390, 768, 1100, 1440 ].each do |width|
    it "em #{width}px o foco não cobre a caixa e o campo abre alinhado ao título" do
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)
      expect(page.evaluate_script("window.innerWidth")).to eq(width)
      rect = ->(element) { page.evaluate_script("arguments[0].getBoundingClientRect().toJSON()", element.native) }

      button = rect.call(title("Item 1"))
      expect(button["left"] - 4).to be >= rect.call(box("Item 1"))["right"]

      open_editor("Item 1")
      expect(rect.call(field)["left"]).to be_within(0.5).of(button["left"])
    ensure
      page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    end
  end

  it "abre com Enter ou Espaço, com o texto selecionado" do
    [ :enter, :space ].each do |key|
      focus_element(title("Item 1"))
      press key

      expect(field.value).to eq("Item 1")
      expect(page.evaluate_script("[document.activeElement.selectionStart, document.activeElement.selectionEnd]")).to eq([ 0, 6 ])
      press :escape
      expect(page).to have_focus_on("Item 1")
    end
  end

  it "salva com Enter e devolve o foco ao título atualizado" do
    open_editor("Item 1")
    press "Mercado", :enter

    expect(page).to have_focus_on("Mercado")
    expect(page).to have_css("button[aria-label='Editar título Mercado']", text: "Mercado")
    expect(page).not_to have_text(error_message)
    expect(saved_title(1)).to eq("Mercado")
  end

  it "cancela com Esc sem enviar e devolve o foco" do
    count_submissions
    open_editor("Item 1")
    press "Outro", :escape

    expect(page).to have_focus_on("Item 1")
    expect(title("Item 1")).to have_text("Item 1")
    expect(submissions).to eq(0)
  end

  it "salva com Tab e o foco segue adiante" do
    count_submissions
    open_editor("Item 1")
    press "Padaria", :tab

    expect(page).to have_css("button[aria-label='Editar título Padaria']")
    expect(saved_title(1)).to eq("Padaria")
    expect(submissions).to eq(1)
    expect(page).not_to have_focus_on("Padaria")
    expect(page.evaluate_script("document.activeElement.closest('[role=row]')?.id")).to eq(row_element(1)[:id])
  end

  it "não envia título vazio nem igual" do
    count_submissions

    [ [ :backspace ], [ "Item 1" ] ].each do |keys|
      open_editor("Item 1")
      press(*keys, :enter)

      expect(page).to have_focus_on("Item 1")
      expect(title("Item 1")).to have_text("Item 1")
    end
    expect(submissions).to eq(0)
  end

  it "na falha de validação restaura o título, foca e avisa" do
    open_editor("Item 1")
    press "a" * 121, :enter

    expect(page).to have_css("#flash_messages", text: error_message, count: 1)
    expect(page).to have_focus_on("Item 1")
    expect(title("Item 1")).to have_text("Item 1")
    expect(saved_title(1)).to eq("Item 1")
  end

  it "com erro 500 fica na tela, restaura o título e avisa" do
    allow_any_instance_of(TransactionsController).to receive(:update) do |controller|
      controller.render plain: "boom", status: :internal_server_error
    end
    open_editor("Item 1")
    press "Novo", :enter

    expect(page).to have_css("#flash_messages", text: error_message, count: 1)
    expect(page).to have_focus_on("Item 1")
    expect(title("Item 1")).to have_text("Item 1")
    expect(page).not_to have_text("boom")
  end

  it "sem rede restaura o título, foca e avisa" do
    open_editor("Item 1")
    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    press "Novo", :enter

    expect(page).to have_css("#flash_messages", text: error_message, count: 1)
    expect(page).to have_focus_on("Item 1")
    expect(title("Item 1")).to have_text("Item 1")
  ensure
    page.driver.browser.delete_network_conditions
  end

  it "mantém a linha marcada e o contador certo ao renomear (CA 8)" do
    box("Item 1").click
    box("Item 2").click
    expect(page).to have_css("[data-bulk-selection-target=count]", text: "2 selecionados")

    open_editor("Item 1")
    press "Feira", :enter

    expect(page).to have_focus_on("Feira")
    expect(box("Feira")).to be_checked
    expect(box("Item 2")).to be_checked
    expect(page).to have_css("[data-bulk-selection-target=count]", text: "2 selecionados")

    open_editor("Feira")
    press "a" * 121, :enter

    expect(page).to have_css("#flash_messages", text: error_message)
    expect(box("Feira")).to be_checked
    expect(page).to have_css("[data-bulk-selection-target=count]", text: "2 selecionados")
  end

  it "ignora Enter e Esc enquanto o teclado está compondo" do
    count_submissions
    open_editor("Item 1")
    press "Pão"
    compose_key("Enter")
    compose_key("Escape")

    expect(field.value).to eq("Pão")
    expect(submissions).to eq(0)
  end

  it "renomeia recorrências da mesma forma" do
    recurrence = create(:recurrence, user: user, title: "Aluguel")
    visit recurrences_path

    open_editor("Aluguel")
    press "Condomínio", :enter

    expect(page).to have_focus_on("Condomínio")
    expect(recurrence.reload.title).to eq("Condomínio")

    open_editor("Condomínio")
    press "a" * 121, :enter

    expect(page).to have_css("#flash_messages", text: error_message, count: 1)
    expect(page).to have_focus_on("Condomínio")
  end

  it "ao trocar de plano não leva o foco ao botão de outro plano" do
    free = Plan.find_by(key: "free") || create(:plan, :free)
    create(:plan, :pro) unless Plan.exists?(key: "pro")
    create(:plan, :enterprise) unless Plan.exists?(key: "enterprise")
    user.update!(plan: free)
    visit plans_path

    focus_element(find("#plans_grid a[href='#{review_plan_path('pro')}']"))
    press :enter
    confirm = find("#plan_change_drawer button[type=submit]")
    focus_element(confirm)
    press :enter

    expect(page).to have_css("#plan_change_drawer[aria-hidden=true]", visible: :all)
    expect(page).to have_css("#plans_grid button[disabled]", text: "Plano atual")
    # O painel devolve o foco ao conteúdo depois da animação de fechar
    expect(page).to have_css("#current_plan_card:focus, main h1:focus")
    expect(page.evaluate_script("Boolean(document.activeElement.closest('#plans_grid'))")).to be(false)
  end

  it "aparece na ajuda no Dashboard e em Recorrências" do
    [ root_path, recurrences_path ].each do |path|
      visit path
      press "?"

      expect(page).to have_css("dialog[open] .ui-shortcut-row", text: /Renomear.*Tab.*depois.*Enter/m)
    end
  end
end
