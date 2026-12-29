# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Transactions CRUD and Hotwire Reactivity (TransactionsController)", type: :request do
  let!(:user) { create(:user, email: "user@example.com") }
  let!(:other_user) { create(:user, email: "other@example.com") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Authentication Guardrails" do
    let!(:transaction) { create(:transaction, user: user) }

    it "redirects unauthenticated GET /transactions/new to /login" do
      get new_transaction_path
      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Faça login para continuar.")
    end

    it "redirects unauthenticated POST /transactions to /login" do
      post transactions_path, params: { transaction: { title: "Test", amount: 100 } }
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated GET /transactions/:id/edit to /login" do
      get edit_transaction_path(transaction)
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated PATCH /transactions/:id to /login" do
      patch transaction_path(transaction), params: { transaction: { title: "New Title" } }
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated DELETE /transactions/:id to /login" do
      delete transaction_path(transaction)
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated DELETE /transactions/bulk_destroy to /login" do
      delete bulk_destroy_transactions_path, params: { transaction_ids: [ transaction.id ] }
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated PATCH /transactions/bulk_update to /login" do
      patch bulk_update_transactions_path, params: { transaction_ids: [ transaction.id ], bulk: { payment_method: "debit" } }
      expect(response).to redirect_to(login_path)
    end
  end

  context "when authenticated" do
    before do
      sign_in(user)
      expect(session[:user_id]).to eq(user.id)
    end

    describe "GET /transactions/new" do
      it "renders HTTP 200 with the transaction form" do
        get new_transaction_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="transaction_form_container">')
        expect(response.body).to include('id="transaction_drawer_title"')
        expect(response.body).to include("turbo:submit-end-&gt;drawer#handleSubmitEnd")
        expect(response.body).to include("Nova Movimentação")
        expect(response.body).to include('name="transaction[title]"')
        expect(response.body).to include('name="transaction[amount]"')
        expect(response.body).to include('name="transaction[transaction_type]"')
        expect(response.body).to include('name="transaction[payment_method]"')
        expect(response.body).to include('name="transaction[occurred_at]"')
      end

      it "renders localized labels in English without hardcoded Portuguese text" do
        post change_locale_path(locale: "en")
        get new_transaction_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("New Transaction")
        expect(response.body).to include("Back to Dashboard")
        expect(response.body).not_to include("Voltar ao Dashboard")
      end
    end

    describe "POST /transactions (create)" do
      context "with HTML format" do
        let(:valid_params) do
          {
            transaction: {
              title: "Supermercado Semanal",
              amount: "250.75",
              transaction_type: "expense",
              payment_method: "pix",
              occurred_at: Date.current.to_s
            }
          }
        end

        it "creates transaction and redirects to root_path with notice and captures telemetry" do
          allow(TelemetryService).to receive(:capture).and_call_original
          expect(TelemetryService).to receive(:capture).with(
            "transaction_created",
            {
              transaction_type: "expense",
              payment_method: "pix"
            }
          )
          expect do
            post transactions_path, params: valid_params
          end.to change(user.transactions, :count).by(1)

          expect(response).to redirect_to(root_path)
          follow_redirect!
          expect(response.body).to include("Movimentação registrada.")
        end
      end

      context "with Turbo Stream format" do
        let(:expense_params) do
          {
            transaction: {
              title: "Café da Manhã",
              amount: "35.50",
              transaction_type: "expense",
              payment_method: "pix",
              occurred_at: Date.current.to_s
            }
          }
        end

        let(:income_params) do
          {
            transaction: {
              title: "Freelance Design",
              amount: "1500.00",
              transaction_type: "income",
              occurred_at: Date.current.to_s
            }
          }
        end

        it "creates an expense transaction and returns the 3 canonical Turbo Stream updates" do
          expect do
            post transactions_path, params: expense_params, as: :turbo_stream
          end.to change(user.transactions, :count).by(1)

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")

          created_transaction = user.transactions.order(:created_at).last
          expect(created_transaction.title).to eq("Café da Manhã")
          expect(created_transaction.amount).to eq(BigDecimal("35.50"))
          expect(created_transaction.payment_method).to eq("pix")
          expect(created_transaction).to be_expense

          # Turbo Stream contract validations
          expect(response.body).to include('<turbo-stream action="prepend" target="transactions_table_body">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_charts">')
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
          expect(response.body).to include('<turbo-frame id="dashboard_charts">')
          expect(response.body).to include('<turbo-stream action="update" target="transaction_form_container">')
          expect(response.body).to include('<turbo-stream action="update" target="transactions_count">')
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("Movimentação registrada.")

          # Form reset in transaction_form_container
          expect(response.body).to include("Salvar Movimentação")

          # Table row rendered with details
          expect(response.body).to include(created_transaction.title)
          expect(response.body).to include("R$ 35,50")

          # Updated metrics in dashboard_metrics
          expect(response.body).to include('data-testid="card-expense"')
        end

        it "creates an income transaction clearing payment_method automatically" do
          expect do
            post transactions_path, params: income_params.deep_merge(transaction: { payment_method: "pix" }), as: :turbo_stream
          end.to change(user.transactions, :count).by(1)

          created_transaction = user.transactions.order(:created_at).last
          expect(created_transaction.title).to eq("Freelance Design")
          expect(created_transaction).to be_income
          expect(created_transaction.payment_method).to be_nil

          expect(response).to have_http_status(:ok)
          expect(response.body).to include('<turbo-stream action="prepend" target="transactions_table_body">')
          expect(response.body).to include("Receita")
        end
      end

      context "with invalid parameters" do
        it "returns 422 Unprocessable Content when amount is zero or negative without capturing telemetry" do
          expect(TelemetryService).not_to receive(:capture)
          expect do
            post transactions_path, params: {
              transaction: {
                title: "Invalido",
                amount: "0",
                transaction_type: "expense",
                payment_method: "pix",
                occurred_at: Date.current.to_s
              }
            }, as: :turbo_stream
          end.not_to change(Transaction, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('<turbo-stream action="update" target="transaction_form_container">')
          expect(response.body).to include('data-controller="scroll-to"')
          expect(response.body).to include("Valor deve ser maior que 0")
          expect(response.body).to include('value="Invalido"')
        end

        it "returns 422 Unprocessable Content when expense has no payment_method" do
          expect do
            post transactions_path, params: {
              transaction: {
                title: "Despesa sem método",
                amount: "100.00",
                transaction_type: "expense",
                payment_method: "",
                occurred_at: Date.current.to_s
              }
            }, as: :turbo_stream
          end.not_to change(Transaction, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('<turbo-stream action="update" target="transaction_form_container">')
          expect(response.body).to include('data-controller="scroll-to"')
          expect(response.body).to include("Forma de Pagamento não pode ficar em branco")
        end

        it "returns 422 Unprocessable Content on HTML format as well" do
          expect do
            post transactions_path, params: {
              transaction: {
                title: "",
                amount: "-10",
                transaction_type: "expense",
                occurred_at: ""
              }
            }
          end.not_to change(Transaction, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Por favor, corrija os erros abaixo")
        end
      end
    end

    describe "GET /transactions/:id/edit" do
      let!(:transaction) { create(:transaction, :expense, user: user, title: "Aluguel", amount: 1500) }

      it "renders HTTP 200 with the edit form scoped to the transaction_form_container frame" do
        get edit_transaction_path(transaction)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="transaction_form_container">')
        expect(response.body).to include("Editar Movimentação")
        expect(response.body).to include("Salvar Movimentação")
        expect(response.body).to include('value="Aluguel"')
        expect(response.body).to include('value="1500.0"')
      end
    end

    describe "PATCH /transactions/:id (update)" do
      let!(:transaction) { create(:transaction, :expense, user: user, title: "Original", amount: 100, payment_method: "pix") }

      context "with HTML format" do
        it "updates the transaction and redirects to root_path with notice capturing telemetry" do
          allow(TelemetryService).to receive(:capture).and_call_original
          expect(TelemetryService).to receive(:capture).with(
            "transaction_updated",
            {
              transaction_type: "expense",
              payment_method: "pix"
            }
          )
          patch transaction_path(transaction), params: {
            transaction: { title: "Original Atualizado", amount: 150 }
          }

          expect(response).to redirect_to(root_path)
          follow_redirect!
          expect(response.body).to include("Movimentação atualizada.")
          expect(transaction.reload.title).to eq("Original Atualizado")
          expect(transaction.amount).to eq(BigDecimal("150.0"))
        end
      end

      context "with Turbo Stream format" do
        it "updates transaction, recalculates metrics and responds with replace streams" do
          patch transaction_path(transaction), params: {
            transaction: { title: "Compra Atualizada", amount: 350.00 }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")

          expect(response.body).to include("<turbo-stream action=\"replace\" target=\"transaction_#{transaction.id}\">")
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_charts">')
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
          expect(response.body).to include('<turbo-frame id="dashboard_charts">')
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("Movimentação atualizada.")

          expect(transaction.reload.title).to eq("Compra Atualizada")
          expect(transaction.amount).to eq(BigDecimal("350.00"))

          expect(response.body).to include("Compra Atualizada")
          expect(response.body).to include("R$ 350,00")
        end

        it "updates transaction downwards (e.g. 100 to 99), recalculating total expense, balance and period result" do
          patch transaction_path(transaction), params: {
            transaction: { amount: 99.00 }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")

          # Target stream contains the dashboard_metrics turbo frame to prevent DOM destruction
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')

          expect(transaction.reload.amount).to eq(BigDecimal("99.00"))

          # Table row contains updated value
          expect(response.body).to include("<div id=\"transaction_#{transaction.id}\"")
          expect(response.body).to include('role="row"')
          expect(response.body).to include("R$ 99,00")

          # Metric cards reflect the reduced amount (Saídas = R$ 99,00)
          expect(response.body).to include('data-testid="card-expense"')
          expect(response.body).to include('data-testid="card-accumulated-balance"')
          expect(response.body).to include("-R$ 99,00")
        end

        it "preserves target frame across sequential updates allowing consecutive updates without page refresh" do
          # First update from 100 to 99
          patch transaction_path(transaction), params: {
            transaction: { amount: 99.00 }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
          expect(transaction.reload.amount).to eq(BigDecimal("99.00"))

          # Second update downwards from 99 to 95
          patch transaction_path(transaction), params: {
            transaction: { amount: 95.00 }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
          expect(transaction.reload.amount).to eq(BigDecimal("95.00"))
          expect(response.body).to include("R$ 95,00")
          expect(response.body).to include("-R$ 95,00")
        end

        context "with inline editing" do
          it "updates title inline without replacing transaction_form_container" do
            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { title: "Supermercado Semanal" }
            }, as: :turbo_stream

            expect(response).to have_http_status(:ok)
            expect(response.body).to include("<div id=\"transaction_#{transaction.id}\"")
            expect(response.body).to include("Supermercado Semanal")
            expect(response.body).not_to include('<turbo-stream action="replace" target="transaction_form_container">')
            expect(response.body).not_to include('<turbo-stream action="prepend" target="flash_messages">')
            expect(transaction.reload.title).to eq("Supermercado Semanal")
          end

          it "adds the title error toast when the inline title is rejected" do
            patch transaction_path(transaction), params: { inline: true, transaction: { title: "a" * 121 } }, as: :turbo_stream

            expect(response).to have_http_status(:unprocessable_content)
            expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">', I18n.t("shortcuts.title_save_error"))
          end

          it "updates payment method inline" do
            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { payment_method: "boleto" }
            }, as: :turbo_stream

            expect(response).to have_http_status(:ok)
            expect(response.body).to include("Boleto")
            expect(transaction.reload.payment_method).to eq("boleto")
          end

          it "renders translated payment badges in Portuguese (Débito and Dinheiro)" do
            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { payment_method: "debit" }
            }, as: :turbo_stream
            expect(response.body).to include("Débito")

            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { payment_method: "cash" }
            }, as: :turbo_stream
            expect(response.body).to include("Dinheiro")
          end

          it "renders translated payment badges in English (Debit and Cash)" do
            post change_locale_path(locale: "en")

            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { payment_method: "debit" }
            }, as: :turbo_stream
            expect(response.body).to include("Debit")

            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { payment_method: "cash" }
            }, as: :turbo_stream
            expect(response.body).to include("Cash")
          end

          it "switches transaction type inline between expense and income" do
            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { transaction_type: "income" }
            }, as: :turbo_stream

            expect(response).to have_http_status(:ok)
            expect(transaction.reload.transaction_type).to eq("income")
            expect(transaction.payment_method).to be_nil
          end

          it "restores original row when inline update is invalid" do
            patch transaction_path(transaction), params: {
              inline: true,
              transaction: { title: "" }
            }, as: :turbo_stream

            expect(response).to have_http_status(:unprocessable_content)
            expect(response.body).to include("<turbo-stream action=\"replace\" target=\"transaction_#{transaction.id}\">")
            expect(transaction.reload.title).not_to be_blank
          end
        end
      end

      context "with invalid parameters" do
        it "returns 422 Unprocessable Content and does not update record" do
          patch transaction_path(transaction), params: {
            transaction: { amount: -50 }
          }, as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('<turbo-stream action="update" target="transaction_form_container">')
          expect(response.body).to include('data-controller="scroll-to"')
          expect(response.body).to include("Valor deve ser maior que 0")
          expect(response.body).to include('value="Original"')
          expect(transaction.reload.amount).to eq(BigDecimal("100.0"))
        end
      end
    end

    describe "DELETE /transactions/:id (destroy)" do
      let!(:transaction) { create(:transaction, :expense, user: user, title: "Para Excluir", amount: 80, payment_method: "cash") }

      context "with HTML format" do
        it "destroys the transaction and redirects with 303 see_other capturing telemetry" do
          allow(TelemetryService).to receive(:capture).and_call_original
          expect(TelemetryService).to receive(:capture).with(
            "transaction_deleted",
            {
              transaction_type: "expense"
            }
          )
          expect do
            delete transaction_path(transaction)
          end.to change(user.transactions, :count).by(-1)

          expect(response).to redirect_to(root_path)
          expect(response).to have_http_status(:see_other)
          follow_redirect!
          expect(response.body).to include("Movimentação excluída.")
        end
      end

      context "with Turbo Stream format" do
        it "destroys the transaction and renders remove and replace turbo streams" do
          expect do
            delete transaction_path(transaction), as: :turbo_stream
          end.to change(user.transactions, :count).by(-1)

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")

          expect(response.body).to include("<turbo-stream action=\"remove\" target=\"transaction_#{transaction.id}\">")
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_charts">')
          expect(response.body).to include('<turbo-frame id="dashboard_metrics">')
          expect(response.body).to include('<turbo-frame id="dashboard_charts">')
          expect(response.body).to include('<turbo-stream action="update" target="transactions_count">')
          expect(response.body).to include('<turbo-stream action="update" target="transactions_table_body">')
          expect(response.body).to include('id="empty_transactions_row"')
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("Movimentação excluída.")
        end
      end
    end

    describe "Multi-Tenant Isolation (RF-002)" do
      let!(:other_user_transaction) do
        create(:transaction, :expense, user: other_user, title: "Gasto Secreto Outro Usuário", amount: 9999, payment_method: "pix")
      end

      it "returns strictly 404 Not Found on GET /transactions/:id/edit for another user's transaction" do
        get edit_transaction_path(other_user_transaction)
        expect(response).to have_http_status(:not_found)
      end

      it "returns strictly 404 Not Found on PATCH /transactions/:id and does not modify the record" do
        patch transaction_path(other_user_transaction), params: { transaction: { title: "Hacked Title", amount: 1 } }

        expect(response).to have_http_status(:not_found)
        expect(other_user_transaction.reload.title).to eq("Gasto Secreto Outro Usuário")
        expect(other_user_transaction.amount).to eq(BigDecimal("9999.0"))
      end

      it "returns strictly 404 Not Found on DELETE /transactions/:id and does not delete the record" do
        expect do
          delete transaction_path(other_user_transaction)
        end.not_to change(Transaction, :count)

        expect(response).to have_http_status(:not_found)
        expect(Transaction.exists?(other_user_transaction.id)).to be true
      end
    end

    describe "Period awareness during Hotwire mutations" do
      it "recalculates metrics respecting the active session period range" do
        # Setup session for period day
        get dashboard_path(period: "day")
        expect(session[:dashboard_period]).to eq("day")

        # Historical transaction outside day range (yesterday)
        create(:transaction, :income, user: user, amount: 1000, occurred_at: 1.day.ago)

        # Create transaction on the active day (today)
        post transactions_path, params: {
          transaction: {
            title: "Almoço do Dia",
            amount: "50.00",
            transaction_type: "expense",
            payment_method: "pix",
            occurred_at: Time.current.to_s
          }
        }, as: :turbo_stream

        expect(response).to have_http_status(:ok)
        # Total Saídas do dia: R$ 50,00
        expect(response.body).to include("R$ 50,00")
        # Resultado do dia: - R$ 50,00
        expect(response.body).to include("- R$ 50,00")
        # Saldo Acumulado total: 1000 - 50 = R$ 950,00
        expect(response.body).to include("R$ 950,00")
      end
    end

    describe "DELETE /transactions/bulk_destroy" do
      let!(:tx1) { create(:transaction, :expense, user: user, title: "Uber Lote 1", amount: 45, payment_method: "pix", occurred_at: Time.current) }
      let!(:tx2) { create(:transaction, :expense, user: user, title: "Uber Lote 2", amount: 55, payment_method: "debit", occurred_at: Time.current) }
      let!(:tx_keep) { create(:transaction, :income, user: user, title: "Salário Mantido", amount: 1000, occurred_at: Time.current) }
      let!(:other_tx) { create(:transaction, :expense, user: other_user, title: "Outro Tenant", amount: 999, payment_method: "pix", occurred_at: Time.current) }

      context "with Turbo Stream format" do
        it "deletes selected user transactions, updates frames, preserves filters, and captures telemetry" do
          allow(TelemetryService).to receive(:capture).and_call_original
          expect(TelemetryService).to receive(:capture).with("transactions_bulk_deleted", { count: 2 })

          expect do
            delete bulk_destroy_transactions_path,
                   params: {
                     transaction_ids: [ tx1.id, tx2.id ],
                     period: "month",
                     query: "Salário"
                   },
                   as: :turbo_stream
          end.to change(user.transactions, :count).by(-2)

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
          expect(response.body).to include('<turbo-stream action="update" target="transactions_list">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_charts">')
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("2 movimentações excluídas.")
          expect(response.body).to include("Salário Mantido")
          expect(response.body).not_to include("Uber Lote 1")
        end

        it "keeps pagination links pointed to /dashboard and clamps out-of-range page after deletion" do
          extra_txs = create_list(:transaction, 26, :expense, user: user, payment_method: "pix", occurred_at: Time.current)

          delete bulk_destroy_transactions_path,
                 params: {
                   transaction_ids: [ tx1.id ],
                   period: "month",
                   page: 2
                 },
                 as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("/dashboard?")
          expect(response.body).not_to match(%r{href="/transactions/bulk_destroy})

          # Delete all records on page 2 so total drops to <= 25 and page clamps to 1
          delete bulk_destroy_transactions_path,
                 params: {
                   transaction_ids: extra_txs.last(4).map(&:id),
                   period: "month",
                   page: 2
                 },
                 as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Salário Mantido")
        end

        it "returns 422 with alert toast when selection is empty" do
          expect do
            delete bulk_destroy_transactions_path, params: { transaction_ids: [] }, as: :turbo_stream
          end.not_to change(Transaction, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("Selecione ao menos uma movimentação.")
        end

        it "enforces multi-tenant isolation on bulk_destroy" do
          expect do
            delete bulk_destroy_transactions_path,
                   params: { transaction_ids: [ other_tx.id ] },
                   as: :turbo_stream
          end.not_to change(Transaction, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Nenhuma movimentação válida encontrada para a ação.")
          expect(Transaction.exists?(other_tx.id)).to be(true)

          expect do
            delete bulk_destroy_transactions_path,
                   params: { transaction_ids: [ tx1.id, other_tx.id ] },
                   as: :turbo_stream
          end.to change(user.transactions, :count).by(-1)

          expect(response).to have_http_status(:ok)
          expect(Transaction.exists?(tx1.id)).to be(false)
          expect(Transaction.exists?(other_tx.id)).to be(true)
        end
      end

      context "with HTML format" do
        it "deletes transactions and redirects with 303 see_other preserving context params" do
          expect do
            delete bulk_destroy_transactions_path,
                   params: { transaction_ids: [ tx1.id ], period: "month", query: "Salário" }
          end.to change(user.transactions, :count).by(-1)

          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to(dashboard_path(period: "month", query: "Salário"))
          follow_redirect!
          expect(response.body).to include("1 movimentação excluída.")
        end

        it "renders 422 when selection is empty" do
          delete bulk_destroy_transactions_path, params: { transaction_ids: [] }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Selecione ao menos uma movimentação.")
        end
      end
    end

    describe "PATCH /transactions/bulk_update" do
      let!(:expense1) { create(:transaction, :expense, user: user, title: "Almoço", amount: 60, payment_method: "pix", occurred_at: Time.current) }
      let!(:expense2) { create(:transaction, :expense, user: user, title: "Jantar", amount: 80, payment_method: "cash", occurred_at: Time.current) }
      let!(:income1) { create(:transaction, :income, user: user, title: "Bônus", amount: 500, occurred_at: Time.current) }
      let!(:other_expense) { create(:transaction, :expense, user: other_user, title: "Outro", amount: 300, payment_method: "pix", occurred_at: Time.current) }

      context "with Turbo Stream format" do
        it "updates transaction_type to income, clears payment_method, captures telemetry, and preserves filter params" do
          allow(TelemetryService).to receive(:capture).and_call_original
          expect(TelemetryService).to receive(:capture).with(
            "transactions_bulk_updated",
            { count: 2, updated_fields: %w[transaction_type payment_method] }
          )

          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, expense2.id ],
                  bulk: { transaction_type: "income" },
                  period: "month",
                  transaction_type: "expense"
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
          expect(response.body).to include('<turbo-stream action="update" target="transactions_list">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_metrics">')
          expect(response.body).to include('<turbo-stream action="replace" target="dashboard_charts">')
          expect(response.body).to include('<turbo-stream action="prepend" target="flash_messages">')
          expect(response.body).to include("2 movimentações atualizadas.")

          expect(expense1.reload).to have_attributes(transaction_type: "income", payment_method: nil)
          expect(expense2.reload).to have_attributes(transaction_type: "income", payment_method: nil)
        end

        it "updates payment_method on eligible expenses without colliding with filter params and informs skipped incomes (RF-003)" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, income1.id ],
                  bulk: { payment_method: "debit" },
                  payment_method: "pix"
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("1 movimentação atualizada.")
          expect(response.body).to include("1 entrada ignorada (forma de pagamento aplica-se apenas às saídas).")
          expect(expense1.reload.payment_method).to eq("debit")
          expect(income1.reload.payment_method).to be_nil
        end

        it "pluralizes skipped incomes notice in mixed selection and omits it for expenses-only selection" do
          income2 = create(:transaction, :income, user: user, title: "Dividendos", amount: 250, occurred_at: Time.current)

          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, expense2.id, income1.id, income2.id ],
                  bulk: { payment_method: "boleto" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("2 movimentações atualizadas. 2 entradas ignoradas (forma de pagamento aplica-se apenas às saídas).")

          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, expense2.id ],
                  bulk: { payment_method: "cash" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("2 movimentações atualizadas.")
          expect(response.body).not_to include("ignorada")
        end

        it "localizes the skipped incomes notice in English when locale is en" do
          post change_locale_path(locale: "en"), headers: { "HTTP_REFERER" => dashboard_url }

          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, income1.id ],
                  bulk: { payment_method: "debit" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("1 transaction updated. 1 income skipped (payment method applies only to expenses).")
        end

        it "supports flat bulk_transaction_type and bulk_payment_method parameters" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ income1.id ],
                  bulk_transaction_type: "expense",
                  bulk_payment_method: "boleto"
                },
                as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(income1.reload).to have_attributes(transaction_type: "expense", payment_method: "boleto")
        end

        it "returns 422 when changing to expense without payment_method" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ income1.id ],
                  bulk: { transaction_type: "expense" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Informe uma forma de pagamento válida ao alterar para Saída.")
          expect(income1.reload.transaction_type).to eq("income")
        end

        it "returns 422 when updating payment_method with only income transactions selected" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ income1.id ],
                  bulk: { payment_method: "debit" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("A forma de pagamento só pode ser alterada em movimentações do tipo Saída.")
        end

        it "returns 422 instead of 500 when bulk parameter is malformed" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id ],
                  bulk: "not_a_hash"
                },
                as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Selecione uma alteração válida para aplicar em lote.")
        end

        it "enforces multi-tenant isolation on bulk_update" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ other_expense.id ],
                  bulk: { payment_method: "debit" }
                },
                as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(other_expense.reload.payment_method).to eq("pix")
        end
      end

      context "with HTML format" do
        it "updates records and redirects with 303 see_other preserving context params" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id ],
                  bulk: { payment_method: "boleto" },
                  period: "month",
                  query: "Almoço"
                }

          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to(dashboard_path(period: "month", query: "Almoço"))
          expect(flash[:notice]).to eq("1 movimentação atualizada.")
          expect(expense1.reload.payment_method).to eq("boleto")
        end

        it "includes skipped incomes notice in flash on mixed selection redirect" do
          patch bulk_update_transactions_path,
                params: {
                  transaction_ids: [ expense1.id, income1.id ],
                  bulk: { payment_method: "boleto" }
                }

          expect(response).to have_http_status(:see_other)
          expect(flash[:notice]).to eq("1 movimentação atualizada. 1 entrada ignorada (forma de pagamento aplica-se apenas às saídas).")
          expect(expense1.reload.payment_method).to eq("boleto")
          expect(income1.reload.payment_method).to be_nil
        end
      end
    end
  end
end
