# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceSchedulerWorker, type: :worker do
  before do
    Sidekiq::Testing.fake!
    Sidekiq::Worker.clear_all
  end

  describe "configurações de fila e retry do Sidekiq" do
    it "utiliza a fila :default" do
      expect(described_class.get_sidekiq_options["queue"]).to eq(:default)
    end

    it "configura 3 tentativas de retry" do
      expect(described_class.get_sidekiq_options["retry"]).to eq(3)
    end
  end

  describe "#perform" do
    let(:today) { Date.new(2026, 11, 6) }

    it "delega a varredura para RecurrenceProcessorService com a data corrente" do
      travel_to today do
        allow(RecurrenceProcessorService).to receive(:call)

        described_class.new.perform

        expect(RecurrenceProcessorService).to have_received(:call).with(reference_date: today)
      end
    end

    it "enfileira e executa perfeitamente em modo inline" do
      allow(RecurrenceProcessorService).to receive(:call)

      Sidekiq::Testing.inline! do
        described_class.perform_async
      end

      expect(RecurrenceProcessorService).to have_received(:call).with(reference_date: Date.current)
    end
  end
end
