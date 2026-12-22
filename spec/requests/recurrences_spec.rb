# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Recurrences CRUD and Lifecycle (RecurrencesController)", type: :request do
  let!(:user) { create(:user) }
  let!(:other_user) { create(:user) }

  describe "Authentication Guardrails" do
    let!(:recurrence) { create(:recurrence, user: user) }

    it "redirects unauthenticated GET /recurrences to login" do
      get recurrences_path
      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Faça login para continuar.")
    end

    it "redirects unauthenticated POST /recurrences to login" do
      post recurrences_path, params: { recurrence: { title: "Test", amount: 100 } }
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated GET /recurrences/:id/edit to login" do
      get edit_recurrence_path(recurrence)
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated PATCH /recurrences/:id to login" do
      patch recurrence_path(recurrence), params: { recurrence: { title: "New Title" } }
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated PATCH /recurrences/:id/toggle_active to login" do
      patch toggle_active_recurrence_path(recurrence)
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated DELETE /recurrences/:id to login" do
      delete recurrence_path(recurrence)
      expect(response).to redirect_to(login_path)
    end
  end

  context "when authenticated" do
    before do
      post login_path, params: { login: user.email, password: user.password }
      expect(session[:user_id]).to eq(user.id)
    end

    describe "GET /recurrences (index)" do
      let!(:active_recurrence) do
        create(:recurrence, user: user, title: "Aluguel Apartamento", amount: 2500, active: true)
      end
      let!(:paused_recurrence) do
        create(:recurrence, user: user, title: "Streaming de Vídeo", amount: 55.90, active: false)
      end
      let!(:deleted_recurrence) do
        create(:recurrence, user: user, title: "Academia Antiga", amount: 120, active: false, deleted_at: 1.day.ago)
      end
      let!(:other_user_recurrence) do
        create(:recurrence, user: other_user, title: "Segredo de Outro Usuário", amount: 9999)
      end

      it "renders Penpot type and status badges and hides the next run of paused rules" do
        get recurrences_path

        expect(response.body).to include("Saída", "Ativa", "Pausada", "Mensal · Sem próxima")
        expect(response.body).not_to include("Recorrências Cadastradas", 'id="recurrences_count"')
      end

      it "renders the list of non-deleted recurrences scoped strictly to Current.user" do
        get recurrences_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Aluguel Apartamento")
        expect(response.body).to include("Streaming de Vídeo")
        expect(response.body).to include("2.500,00")
        expect(response.body).to include("55,90")

        # Excludes soft-deleted records and other user's records
        expect(response.body).not_to include("Academia Antiga")
        expect(response.body).not_to include("Segredo de Outro Usuário")
      end
    end

    describe "POST /recurrences (create)" do
      context "with valid parameters" do
        let(:valid_expense_params) do
          {
            recurrence: {
              title: "Condomínio",
              amount: 650.50,
              transaction_type: "expense",
              payment_method: "boleto",
              frequency: "monthly",
              start_date: Date.current,
              end_date: 1.year.from_now.to_date
            }
          }
        end

        let(:valid_income_params) do
          {
            recurrence: {
              title: "Salário CLT",
              amount: 8500.00,
              transaction_type: "income",
              frequency: "monthly",
              start_date: Date.current
            }
          }
        end

        it "creates an expense recurrence, captures telemetry and redirects to index on HTML format" do
          expect(TelemetryService).to receive(:capture).with(
            "recurrence_created",
            {
              frequency: "monthly",
              transaction_type: "expense"
            }
          )

          expect {
            post recurrences_path, params: valid_expense_params
          }.to change(user.recurrences, :count).by(1)

          created = user.recurrences.last
          expect(created.title).to eq("Condomínio")
          expect(created.amount).to eq(BigDecimal("650.50"))
          expect(created.payment_method).to eq("boleto")
          expect(created.active).to be(true)
          expect(created.deleted_at).to be_nil

          expect(response).to redirect_to(recurrences_path)
          follow_redirect!
          expect(response.body).to include("Regra de recorrência criada.")
        end

        it "creates an income recurrence and automatically clears payment_method" do
          expect {
            post recurrences_path, params: valid_income_params
          }.to change(user.recurrences, :count).by(1)

          created = user.recurrences.last
          expect(created.title).to eq("Salário CLT")
          expect(created.income?).to be(true)
          expect(created.payment_method).to be_nil
        end

        it "responds with Turbo Stream prepending the recurrence, resetting the form, and showing flash toast" do
          post recurrences_path, params: valid_expense_params, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
          expect(response.body).to include('turbo-stream action="prepend" target="recurrences_list"')
          expect(response.body).to include('turbo-stream action="update" target="recurrence_form_container"')
          expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
          expect(response.body).to include("1 de 1")
          expect(response.body).to include('turbo-stream action="prepend" target="flash_messages"')
          expect(response.body).to include("Regra de recorrência criada.")
          expect(response.body).to include("Condomínio")
        end

        it "localizes the summary ratio in English on Turbo Stream create" do
          post change_locale_path(locale: "en")
          post recurrences_path, params: valid_expense_params, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("1 of 1")
          expect(response.body).not_to include("1 de 1")
          expect(response.body).to include("Recurrence rule created.")
        end

        it "supports weekly and yearly frequencies" do
          post recurrences_path, params: {
            recurrence: {
              title: "Terapia Semanal",
              amount: 200,
              transaction_type: "expense",
              payment_method: "pix",
              frequency: "weekly",
              start_date: Date.current
            }
          }
          expect(user.recurrences.last.frequency).to eq("weekly")

          post recurrences_path, params: {
            recurrence: {
              title: "Anuidade Cartão",
              amount: 450,
              transaction_type: "expense",
              payment_method: "debit",
              frequency: "yearly",
              start_date: Date.current
            }
          }
          expect(user.recurrences.last.frequency).to eq("yearly")
        end
      end

      context "with invalid parameters" do
        it "rejects amount <= 0 and renders index with 422 Unprocessable Entity" do
          expect {
            post recurrences_path, params: {
              recurrence: {
                title: "Inválido",
                amount: 0,
                transaction_type: "expense",
                payment_method: "pix",
                frequency: "monthly",
                start_date: Date.current
              }
            }
          }.not_to change(Recurrence, :count)

          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.body).to include("deve ser maior que 0")
        end

        it "returns 422 with turbo stream updating recurrence_form_container and scroll-to controller" do
          expect {
            post recurrences_path, params: {
              recurrence: {
                title: "Inválido",
                amount: 0,
                transaction_type: "expense",
                payment_method: "pix",
                frequency: "monthly",
                start_date: Date.current
              }
            }, as: :turbo_stream
          }.not_to change(Recurrence, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include('<turbo-stream action="update" target="recurrence_form_container">')
          expect(response.body).to include('data-controller="scroll-to"')
          expect(response.body).to include("Valor deve ser maior que 0")
          expect(response.body).to include('value="Inválido"')
        end

        it "rejects end_date earlier than start_date with 422 Unprocessable Entity" do
          expect {
            post recurrences_path, params: {
              recurrence: {
                title: "Data Errada",
                amount: 100,
                transaction_type: "expense",
                payment_method: "pix",
                frequency: "monthly",
                start_date: Date.current,
                end_date: 1.day.ago.to_date
              }
            }
          }.not_to change(Recurrence, :count)

          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.body).to include("deve ser maior ou igual à data de início")
        end

        it "rejects expense without payment_method with 422 Unprocessable Entity" do
          expect {
            post recurrences_path, params: {
              recurrence: {
                title: "Sem Método",
                amount: 100,
                transaction_type: "expense",
                payment_method: nil,
                frequency: "monthly",
                start_date: Date.current
              }
            }
          }.not_to change(Recurrence, :count)

          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end

    describe "GET /recurrences/new" do
      it "renders the new recurrence form inside recurrence_form_container with drawer hooks" do
        get new_recurrence_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="recurrence_form_container">')
        expect(response.body).to include('id="recurrence_drawer_title"')
        expect(response.body).to include("turbo:submit-end-&gt;drawer#handleSubmitEnd")
      end
    end

    describe "GET /recurrences/:id/edit" do
      let!(:recurrence) { create(:recurrence, user: user, title: "Internet Fibra") }

      it "renders the edit form for own recurrence" do
        get edit_recurrence_path(recurrence)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Internet Fibra")
      end
    end

    describe "PATCH /recurrences/:id (update)" do
      let!(:recurrence) { create(:recurrence, user: user, title: "Luz", amount: 150.00) }

      it "updates the recurrence attributes on HTML format" do
        patch recurrence_path(recurrence), params: {
          recurrence: {
            title: "Conta de Energia Elétrica",
            amount: 185.30
          }
        }

        expect(response).to redirect_to(recurrences_path)
        follow_redirect!
        expect(response.body).to include("Regra de recorrência atualizada.")
        expect(recurrence.reload.title).to eq("Conta de Energia Elétrica")
        expect(recurrence.amount).to eq(BigDecimal("185.30"))
      end

      it "responds with Turbo Stream replacing the recurrence element and emitting toast" do
        patch recurrence_path(recurrence), params: {
          recurrence: { title: "Energia Solar" }
        }, as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include(%(turbo-stream action="replace" target="recurrence_#{recurrence.id}"))
        expect(response.body).to include('turbo-stream action="prepend" target="flash_messages"')
        expect(response.body).to include("Regra de recorrência atualizada.")
        expect(response.body).to include("Energia Solar")
      end

      context "with inline editing" do
        it "updates title inline without replacing recurrence_form_container" do
          patch recurrence_path(recurrence), params: {
            inline: true,
            recurrence: { title: "Luz Comercial" }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include(%(turbo-stream action="replace" target="recurrence_#{recurrence.id}"))
          expect(response.body).to include("Luz Comercial")
          expect(response.body).not_to include('<turbo-stream action="replace" target="recurrence_form_container">')
          expect(recurrence.reload.title).to eq("Luz Comercial")
        end

        it "updates frequency inline" do
          patch recurrence_path(recurrence), params: {
            inline: true,
            recurrence: { frequency: "yearly" }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Anual")
          expect(recurrence.reload.frequency).to eq("yearly")
        end

        it "updates payment method inline" do
          patch recurrence_path(recurrence), params: {
            inline: true,
            recurrence: { payment_method: "boleto" }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Boleto")
          expect(recurrence.reload.payment_method).to eq("boleto")
        end

        it "restores original recurrence frame when inline update is invalid" do
          patch recurrence_path(recurrence), params: {
            inline: true,
            recurrence: { title: "" }
          }, as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include(%(turbo-stream action="replace" target="recurrence_#{recurrence.id}"))
          expect(recurrence.reload.title).not_to be_blank
        end
      end

      it "renders edit with 422 Unprocessable Entity when params are invalid" do
        patch recurrence_path(recurrence), params: {
          recurrence: { amount: -50 }
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(recurrence.reload.amount).to eq(BigDecimal("150.00"))
      end

      it "returns 422 with turbo stream updating recurrence_form_container and scroll-to on invalid update" do
        patch recurrence_path(recurrence), params: {
          recurrence: { amount: -50 }
        }, as: :turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('<turbo-stream action="update" target="recurrence_form_container">')
        expect(response.body).to include('data-controller="scroll-to"')
        expect(response.body).to include("Valor deve ser maior que 0")
        expect(recurrence.reload.amount).to eq(BigDecimal("150.00"))
      end
    end

    describe "PATCH /recurrences/:id/toggle_active" do
      let!(:recurrence) { create(:recurrence, user: user, active: true) }

      it "pauses an active recurrence (active: false) and captures recurrence_paused telemetry" do
        expect(TelemetryService).to receive(:capture).with(
          "recurrence_paused",
          {
            frequency: recurrence.frequency,
            transaction_type: recurrence.transaction_type
          }
        )

        expect {
          patch toggle_active_recurrence_path(recurrence)
        }.to change { recurrence.reload.active }.from(true).to(false)

        expect(response).to redirect_to(recurrences_path)
        follow_redirect!
        expect(response.body).to include("Status da recorrência atualizado.")
      end

      it "reactivates a paused recurrence (active: true) and captures recurrence_resumed telemetry" do
        recurrence.update!(active: false)

        expect(TelemetryService).to receive(:capture).with(
          "recurrence_resumed",
          {
            frequency: recurrence.frequency,
            transaction_type: recurrence.transaction_type
          }
        )

        expect {
          patch toggle_active_recurrence_path(recurrence)
        }.to change { recurrence.reload.active }.from(false).to(true)
      end

      it "renders toggle_active Turbo Stream replacing only the card with toast and preserving recurrence_form_container" do
        patch toggle_active_recurrence_path(recurrence), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include(%(turbo-stream action="replace" target="recurrence_#{recurrence.id}"))
        expect(response.body).to include("Pausada")
        expect(response.body).to include('turbo-stream action="prepend" target="flash_messages"')
        expect(response.body).to include("Status da recorrência atualizado.")
        expect(response.body).not_to include('target="recurrence_form_container"')
      end
    end

    describe "DELETE /recurrences/:id (destroy & soft-delete RF-006)" do
      let!(:recurrence) { create(:recurrence, user: user, active: true, title: "Serviço Mensal") }
      let!(:past_transaction_1) do
        create(:transaction, user: user, title: "Execução Passada 1", amount: 200, occurred_at: 2.months.ago)
      end
      let!(:past_transaction_2) do
        create(:transaction, user: user, title: "Execução Passada 2", amount: 200, occurred_at: 1.month.ago)
      end

      it "performs soft-delete, captures recurrence_cancelled telemetry, marks active as false, and sets deleted_at" do
        expect(TelemetryService).to receive(:capture).with(
          "recurrence_cancelled",
          {
            frequency: recurrence.frequency,
            transaction_type: recurrence.transaction_type
          }
        )

        freeze_time do
          delete recurrence_path(recurrence)

          expect(response).to redirect_to(recurrences_path)
          expect(response).to have_http_status(:see_other)
          follow_redirect!
          expect(response.body).to include("Regra de recorrência removida.")

          recurrence.reload
          expect(recurrence.deleted_at).to eq(Time.current)
          expect(recurrence.active).to be(false)
          expect(Recurrence.exists?(recurrence.id)).to be(true)
          expect(user.recurrences.not_deleted).not_to include(recurrence)
        end
      end

      it "preserves 100% of user historical transactions upon recurrence soft-delete (RF-006)" do
        initial_transactions_count = user.transactions.count
        initial_transaction_ids = user.transactions.pluck(:id)

        delete recurrence_path(recurrence)

        # All existing transactions remain completely untouched
        expect(user.transactions.count).to eq(initial_transactions_count)
        expect(user.transactions.pluck(:id)).to match_array(initial_transaction_ids)
        expect(Transaction.find(past_transaction_1.id).amount).to eq(past_transaction_1.amount)
        expect(Transaction.find(past_transaction_2.id).amount).to eq(past_transaction_2.amount)
      end

      it "removes the recurrence, updates the summary ratio, renders empty_state when zero, and shows toast" do
        delete recurrence_path(recurrence), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include(%(turbo-stream action="remove" target="recurrence_#{recurrence.id}"))
        expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
        expect(response.body).to include("0 de 0")
        expect(response.body).to include('turbo-stream action="update" target="recurrences_list"')
        expect(response.body).to include('id="empty_state"')
        expect(response.body).to include('turbo-stream action="prepend" target="flash_messages"')
        expect(response.body).to include("Regra de recorrência removida.")
      end

      it "localizes the summary ratio in English on Turbo Stream destroy" do
        post change_locale_path(locale: "en")
        delete recurrence_path(recurrence), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("0 of 0")
        expect(response.body).not_to include("0 de 0")
        expect(response.body).to include("Recurrence rule removed.")
      end

      it "responds with Turbo Stream removing the recurrence row" do
        delete recurrence_path(recurrence), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include(%(turbo-stream action="remove" target="recurrence_#{recurrence.id}"))
      end
    end

    describe "Multi-Tenant Isolation and 404 Indistinguishability (RF-002)" do
      let!(:other_recurrence) { create(:recurrence, user: other_user, title: "Outro Usuário") }
      let!(:soft_deleted_recurrence) do
        create(:recurrence, user: user, active: false, deleted_at: 1.hour.ago, title: "Já Deletada")
      end

      it "returns 404 Not Found when attempting to GET edit on another user's recurrence" do
        get edit_recurrence_path(other_recurrence)
        expect(response).to have_http_status(:not_found)
      end

      it "returns 404 Not Found when attempting to PATCH another user's recurrence" do
        patch recurrence_path(other_recurrence), params: { recurrence: { title: "Hack" } }
        expect(response).to have_http_status(:not_found)
        expect(other_recurrence.reload.title).to eq("Outro Usuário")
      end

      it "returns 404 Not Found when attempting to toggle_active on another user's recurrence" do
        patch toggle_active_recurrence_path(other_recurrence)
        expect(response).to have_http_status(:not_found)
        expect(other_recurrence.reload.active).to be(true)
      end

      it "returns 404 Not Found when attempting to DELETE another user's recurrence" do
        delete recurrence_path(other_recurrence)
        expect(response).to have_http_status(:not_found)
        expect(other_recurrence.reload.deleted_at).to be_nil
      end

      it "returns 404 Not Found when attempting to edit a soft-deleted recurrence" do
        get edit_recurrence_path(soft_deleted_recurrence)
        expect(response).to have_http_status(:not_found)
      end

      it "returns 404 Not Found when attempting to PATCH a soft-deleted recurrence" do
        patch recurrence_path(soft_deleted_recurrence), params: { recurrence: { title: "Reativar" } }
        expect(response).to have_http_status(:not_found)
      end

      it "returns 404 Not Found when attempting to toggle_active on a soft-deleted recurrence" do
        patch toggle_active_recurrence_path(soft_deleted_recurrence)
        expect(response).to have_http_status(:not_found)
      end

      it "returns 404 Not Found when attempting to DELETE an already soft-deleted recurrence" do
        delete recurrence_path(soft_deleted_recurrence)
        expect(response).to have_http_status(:not_found)
      end
    end

    describe "Summary & Sidebar Badge Turbo Stream synchronization (PR 3)" do
      let!(:existing_expense) do
        create(:recurrence, :expense, user: user, title: "Internet", amount: BigDecimal("100.00"), frequency: "monthly", active: true)
      end

      it "updates #recurrences_summary and #sidebar_active_recurrences_count on Turbo Stream create" do
        post recurrences_path, params: {
          recurrence: {
            title: "Salário",
            amount: "4000.00",
            transaction_type: "income",
            frequency: "monthly",
            start_date: Date.current.iso8601,
            active: true
          }
        }, as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
        expect(response.body).to include('id="recurrences_summary"')
        expect(response.body).to include("R$ 4.000,00")
        expect(response.body).to include("R$ 100,00")
        expect(response.body).to include('<turbo-stream action="update" target="sidebar_active_recurrences_count"><template>2</template></turbo-stream>')
      end

      it "updates #recurrences_summary and #sidebar_active_recurrences_count on Turbo Stream update (drawer and inline)" do
        patch recurrence_path(existing_expense), params: {
          inline: "true",
          recurrence: { amount: "250.00" }
        }, as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
        expect(response.body).to include("R$ 250,00")
        expect(response.body).to include('<turbo-stream action="update" target="sidebar_active_recurrences_count"><template>1</template></turbo-stream>')
      end

      it "updates #recurrences_summary and #sidebar_active_recurrences_count on Turbo Stream toggle_active" do
        patch toggle_active_recurrence_path(existing_expense), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
        expect(response.body).to include("0 de 1")
        expect(response.body).to include('<turbo-stream action="update" target="sidebar_active_recurrences_count"><template>0</template></turbo-stream>')
      end

      it "updates #recurrences_summary and #sidebar_active_recurrences_count on Turbo Stream destroy" do
        delete recurrence_path(existing_expense), as: :turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('turbo-stream action="replace" target="recurrences_summary"')
        expect(response.body).to include("0 de 0")
        expect(response.body).to include('<turbo-stream action="update" target="sidebar_active_recurrences_count"><template>0</template></turbo-stream>')
      end
    end
  end
end
