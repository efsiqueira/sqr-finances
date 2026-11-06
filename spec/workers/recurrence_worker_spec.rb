# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceWorker, type: :worker do
  let(:user) { create(:user) }
  let(:recurrence) { create(:recurrence, user: user) }
  let(:target_date) { Date.new(2026, 11, 15) }
  let(:target_date_iso) { "2026-11-15" }

  before do
    Sidekiq::Testing.fake!
    Sidekiq::Worker.clear_all
  end

  describe "configurações de fila e retry do Sidekiq" do
    it "utiliza a fila :default" do
      expect(described_class.get_sidekiq_options["queue"]).to eq(:default)
    end

    it "configura 5 tentativas de retry" do
      expect(described_class.get_sidekiq_options["retry"]).to eq(5)
    end
  end

  describe "#perform" do
    it "delega a materialização para RecurrenceExecutionService com a recorrência e target_date" do
      allow(RecurrenceExecutionService).to receive(:call)

      described_class.new.perform(recurrence.id, target_date_iso)

      expect(RecurrenceExecutionService).to have_received(:call).with(
        recurrence: recurrence,
        target_date: target_date
      )
    end

    it "retorna nil e não chama o serviço se a recorrência não existir" do
      allow(RecurrenceExecutionService).to receive(:call)

      result = described_class.new.perform(999_999_999, target_date_iso)

      expect(result).to be_nil
      expect(RecurrenceExecutionService).not_to have_received(:call)
    end

    it "materializa a transação com sucesso quando executado em modo inline" do
      expect {
        Sidekiq::Testing.inline! do
          described_class.perform_async(recurrence.id, target_date_iso)
        end
      }.to change(Transaction, :count).by(1)
        .and change(RecurrenceExecution, :count).by(1)

      transaction = Transaction.last
      execution = RecurrenceExecution.last

      expect(transaction.title).to eq(recurrence.title)
      expect(execution.recurrence).to eq(recurrence)
      expect(execution.scheduled_for).to eq(target_date)
    end
  end
end
