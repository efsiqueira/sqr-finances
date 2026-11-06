# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceProcessorService do
  let(:user) { create(:user) }

  before do
    Sidekiq::Testing.fake!
    Sidekiq::Worker.clear_all
  end

  describe ".call" do
    subject(:call_service) { described_class.call(reference_date: reference_date) }

    let(:reference_date) { Date.new(2026, 3, 15) }

    context "com diferentes frequências de recorrência (RF-004)" do
      context "frequência semanal (weekly)" do
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "weekly",
            start_date: Date.new(2026, 3, 1), # domingos: 01/03, 08/03, 15/03
            end_date: nil
          )
        end

        it "enfileira um RecurrenceWorker para cada ciclo semanal até reference_date" do
          expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(3)

          enqueued_args = RecurrenceWorker.jobs.map { |j| j["args"] }
          expect(enqueued_args).to contain_exactly(
            [ recurrence.id, "2026-03-01" ],
            [ recurrence.id, "2026-03-08" ],
            [ recurrence.id, "2026-03-15" ]
          )
        end
      end

      context "frequência mensal (monthly)" do
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "monthly",
            start_date: Date.new(2026, 1, 15), # 15/01, 15/02, 15/03
            end_date: nil
          )
        end

        it "enfileira um RecurrenceWorker para cada ciclo mensal até reference_date" do
          expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(3)

          enqueued_args = RecurrenceWorker.jobs.map { |j| j["args"] }
          expect(enqueued_args).to contain_exactly(
            [ recurrence.id, "2026-01-15" ],
            [ recurrence.id, "2026-02-15" ],
            [ recurrence.id, "2026-03-15" ]
          )
        end

        context "com virada de mês em dias no final do mês (ex: 31 de janeiro)" do
          let(:reference_date) { Date.new(2026, 4, 30) }
          let!(:recurrence) do
            create(
              :recurrence,
              user: user,
              frequency: "monthly",
              start_date: Date.new(2026, 1, 31),
              end_date: nil
            )
          end

          it "ajusta corretamente os dias finais de cada mês (31/01, 28/02, 31/03, 30/04)" do
            expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(4)

            enqueued_args = RecurrenceWorker.jobs.map { |j| j["args"] }
            expect(enqueued_args).to contain_exactly(
              [ recurrence.id, "2026-01-31" ],
              [ recurrence.id, "2026-02-28" ],
              [ recurrence.id, "2026-03-31" ],
              [ recurrence.id, "2026-04-30" ]
            )
          end
        end
      end

      context "frequência anual (yearly)" do
        let(:reference_date) { Date.new(2028, 6, 1) }
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "yearly",
            start_date: Date.new(2026, 6, 1), # 01/06/2026, 01/06/2027, 01/06/2028
            end_date: nil
          )
        end

        it "enfileira um RecurrenceWorker para cada ciclo anual até reference_date" do
          expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(3)

          enqueued_args = RecurrenceWorker.jobs.map { |j| j["args"] }
          expect(enqueued_args).to contain_exactly(
            [ recurrence.id, "2026-06-01" ],
            [ recurrence.id, "2027-06-01" ],
            [ recurrence.id, "2028-06-01" ]
          )
        end
      end
    end

    context "com suporte a catch-up retroativo (RF-005)" do
      let!(:recurrence) do
        create(
          :recurrence,
          user: user,
          frequency: "monthly",
          start_date: Date.new(2026, 1, 10),
          end_date: nil
        )
      end

      it "enfileira todos os ciclos retroativos ainda não processados" do
        expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(3)

        enqueued_dates = RecurrenceWorker.jobs.map { |j| j["args"].second }
        expect(enqueued_dates).to eq(%w[2026-01-10 2026-02-10 2026-03-10])
      end
    end

    context "com ciclos já executados previamente (idempotência)" do
      let!(:recurrence) do
        create(
          :recurrence,
          user: user,
          frequency: "monthly",
          start_date: Date.new(2026, 1, 10),
          end_date: nil
        )
      end

      before do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.new(2026, 1, 10))
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.new(2026, 2, 10))
      end

      it "ignora datas já executadas e enfileira apenas as pendentes" do
        expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(1)

        job = RecurrenceWorker.jobs.first
        expect(job["args"]).to eq([ recurrence.id, "2026-03-10" ])
      end

      it "não enfileira nenhum job se todas as datas elegíveis já tiverem sido executadas" do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.new(2026, 3, 10))

        expect { call_service }.not_to change(RecurrenceWorker.jobs, :size)
      end
    end

    context "com filtros de escopo e status da recorrência" do
      it "ignora regras inativas (active: false)" do
        create(
          :recurrence,
          user: user,
          active: false,
          frequency: "monthly",
          start_date: Date.new(2026, 1, 1)
        )

        expect { call_service }.not_to change(RecurrenceWorker.jobs, :size)
      end

      it "ignora regras soft-deletadas (deleted_at presente)" do
        create(
          :recurrence,
          user: user,
          active: false,
          deleted_at: 1.day.ago,
          frequency: "monthly",
          start_date: Date.new(2026, 1, 1)
        )

        expect { call_service }.not_to change(RecurrenceWorker.jobs, :size)
      end

      it "ignora regras com data de início no futuro (start_date > reference_date)" do
        create(
          :recurrence,
          user: user,
          frequency: "monthly",
          start_date: Date.new(2026, 4, 1)
        )

        expect { call_service }.not_to change(RecurrenceWorker.jobs, :size)
      end
    end

    context "com data limite final (end_date)" do
      context "quando end_date limita os ciclos antes da reference_date" do
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "monthly",
            start_date: Date.new(2026, 1, 1),
            end_date: Date.new(2026, 2, 15) # deve gerar 01/01 e 01/02
          )
        end

        it "não ultrapassa o end_date ao enfileirar ciclos" do
          call_service

          enqueued_dates = RecurrenceWorker.jobs.map { |j| j["args"].second }
          expect(enqueued_dates).to contain_exactly("2026-01-01", "2026-02-01")
        end

        it "desativa automaticamente a regra expirada (end_date < reference_date)" do
          expect { call_service }.to change { recurrence.reload.active }.from(true).to(false)
        end
      end

      context "quando end_date é exatamente igual à reference_date" do
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "monthly",
            start_date: Date.new(2026, 1, 15),
            end_date: Date.new(2026, 3, 15)
          )
        end

        it "enfileira o ciclo até a data limite e mantém a regra ativa no dia do término" do
          call_service

          enqueued_dates = RecurrenceWorker.jobs.map { |j| j["args"].second }
          expect(enqueued_dates).to contain_exactly("2026-01-15", "2026-02-15", "2026-03-15")
          expect(recurrence.reload.active).to be(true)
        end
      end

      context "quando end_date está no futuro em relação à reference_date" do
        let!(:recurrence) do
          create(
            :recurrence,
            user: user,
            frequency: "monthly",
            start_date: Date.new(2026, 1, 15),
            end_date: Date.new(2026, 12, 31)
          )
        end

        it "mantém a regra ativa" do
          expect { call_service }.not_to change { recurrence.reload.active }
        end
      end
    end

    context "com múltiplos usuários e múltiplas recorrências ativas" do
      let(:other_user) { create(:user) }

      let!(:user_recurrence) do
        create(
          :recurrence,
          user: user,
          frequency: "monthly",
          start_date: Date.new(2026, 3, 1)
        )
      end

      let!(:other_user_recurrence) do
        create(
          :recurrence,
          user: other_user,
          frequency: "weekly",
          start_date: Date.new(2026, 3, 8)
        )
      end

      it "processa e enfileira para todas as recorrências ativas" do
        expect { call_service }.to change(RecurrenceWorker.jobs, :size).by(3)

        user_jobs = RecurrenceWorker.jobs.select { |j| j["args"].first == user_recurrence.id }
        other_jobs = RecurrenceWorker.jobs.select { |j| j["args"].first == other_user_recurrence.id }

        expect(user_jobs.size).to eq(1)
        expect(other_jobs.size).to eq(2)
      end
    end

    context "formatos aceitos para reference_date" do
      let!(:recurrence) do
        create(
          :recurrence,
          user: user,
          frequency: "monthly",
          start_date: Date.new(2026, 3, 1)
        )
      end

      it "aceita String ISO 8601" do
        described_class.call(reference_date: "2026-03-15")
        expect(RecurrenceWorker.jobs.size).to eq(1)
      end

      it "aceita Time ou DateTime" do
        described_class.call(reference_date: Time.zone.local(2026, 3, 15, 12, 0, 0))
        expect(RecurrenceWorker.jobs.size).to eq(1)
      end

      it "assume Date.current por padrão quando não especificado" do
        travel_to Date.new(2026, 3, 15) do
          described_class.call
          expect(RecurrenceWorker.jobs.size).to eq(1)
        end
      end
    end
  end
end
