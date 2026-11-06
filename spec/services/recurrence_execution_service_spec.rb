# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceExecutionService do
  let(:user) { create(:user) }
  let(:target_date) { Date.new(2026, 11, 15) }
  let(:recurrence) do
    create(
      :recurrence,
      user: user,
      title: "Assinatura de Streaming",
      amount: BigDecimal("55.90"),
      transaction_type: "expense",
      payment_method: "pix",
      frequency: "monthly",
      start_date: Date.new(2026, 1, 1)
    )
  end

  describe ".call" do
    subject(:call_service) { described_class.call(recurrence: recurrence, target_date: target_date) }

    context "quando a materialização é executada com sucesso" do
      it "cria uma transação com os atributos copiados da recorrência" do
        expect { call_service }.to change(Transaction, :count).by(1)

        transaction = Transaction.last
        expect(transaction.user).to eq(user)
        expect(transaction.title).to eq("Assinatura de Streaming")
        expect(transaction.amount).to eq(BigDecimal("55.90"))
        expect(transaction.transaction_type).to eq("expense")
        expect(transaction.payment_method).to eq("pix")
        expect(transaction.occurred_at).to eq(target_date.in_time_zone.middle_of_day)
      end

      it "cria um registro de auditoria e chave de idempotência em RecurrenceExecution" do
        expect { call_service }.to change(RecurrenceExecution, :count).by(1)

        execution = RecurrenceExecution.last
        expect(execution.recurrence).to eq(recurrence)
        expect(execution.financial_transaction).to eq(Transaction.last)
        expect(execution.scheduled_for).to eq(target_date)
      end

      it "retorna a transação criada" do
        result = call_service
        expect(result).to be_a(Transaction)
        expect(result.id).to eq(Transaction.last.id)
      end

      context "com recorrência do tipo receita (income)" do
        let(:recurrence) do
          create(
            :recurrence,
            :income,
            user: user,
            title: "Consultoria Mensal",
            amount: BigDecimal("4500.00"),
            start_date: Date.new(2026, 1, 1)
          )
        end

        it "materializa transação de receita com payment_method nulo" do
          transaction = call_service

          expect(transaction.transaction_type).to eq("income")
          expect(transaction.payment_method).to be_nil
          expect(transaction.amount).to eq(BigDecimal("4500.00"))
        end
      end

      context "quando target_date é informada como string ISO 8601" do
        subject(:call_service) do
          described_class.call(recurrence: recurrence, target_date: "2026-11-15")
        end

        it "converte a string para Date e executa com sucesso" do
          transaction = call_service

          expect(transaction).to be_persisted
          expect(transaction.occurred_at).to eq(Date.new(2026, 11, 15).in_time_zone.middle_of_day)
          expect(RecurrenceExecution.last.scheduled_for).to eq(Date.new(2026, 11, 15))
        end
      end
    end

    context "com idempotência estrita (RF-005)" do
      it "retorna a transação na 1ª chamada e nil na 2ª chamada para a mesma data" do
        first_call_result = described_class.call(recurrence: recurrence, target_date: target_date)
        expect(first_call_result).to be_a(Transaction)

        second_call_result = nil
        expect {
          second_call_result = described_class.call(recurrence: recurrence, target_date: target_date)
        }.not_to change(Transaction, :count)

        expect(second_call_result).to be_nil
        expect(RecurrenceExecution.where(recurrence: recurrence, scheduled_for: target_date).count).to eq(1)
      end

      it "loga em nível INFO quando a execução já foi realizada" do
        described_class.call(recurrence: recurrence, target_date: target_date)

        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).to receive(:info).with("Recurrence ##{recurrence.id} for #{target_date} already executed.")

        described_class.call(recurrence: recurrence, target_date: target_date)
      end

      it "permite materializar ciclos distintos da mesma recorrência" do
        next_month_date = target_date + 1.month

        first_transaction = described_class.call(recurrence: recurrence, target_date: target_date)
        second_transaction = described_class.call(recurrence: recurrence, target_date: next_month_date)

        expect(first_transaction).to be_persisted
        expect(second_transaction).to be_persisted
        expect(first_transaction.id).not_to eq(second_transaction.id)
        expect(RecurrenceExecution.where(recurrence: recurrence).count).to eq(2)
      end

      context "quando ocorre concorrência e o banco dispara ActiveRecord::RecordNotUnique" do
        it "captura ActiveRecord::RecordNotUnique, loga INFO e não cria transação órfã" do
          allow(RecurrenceExecution).to receive(:create!).and_raise(
            ActiveRecord::RecordNotUnique.new("duplicate key value violates unique constraint")
          )

          allow(Rails.logger).to receive(:info).and_call_original
          expect(Rails.logger).to receive(:info).with("Recurrence ##{recurrence.id} for #{target_date} already executed.")

          result = nil
          expect {
            result = described_class.call(recurrence: recurrence, target_date: target_date)
          }.not_to change(Transaction, :count)

          expect(result).to be_nil
        end
      end
    end

    context "com preservação após exclusão manual da transação (RF-006 e ADR-004)" do
      it "não recria a transação se o usuário deletou o registro gerado" do
        transaction = call_service
        execution = RecurrenceExecution.find_by!(recurrence: recurrence, scheduled_for: target_date)
        expect(execution.financial_transaction).to eq(transaction)

        # Usuário apaga a transação manualmente
        transaction.destroy!

        # Execução permanece com transaction_id = nil
        expect(execution.reload.transaction_id).to be_nil

        # Nova execução para o mesmo ciclo
        subsequent_call_result = nil
        expect {
          subsequent_call_result = described_class.call(recurrence: recurrence, target_date: target_date)
        }.not_to change(Transaction, :count)

        expect(subsequent_call_result).to be_nil
        expect(RecurrenceExecution.where(recurrence: recurrence, scheduled_for: target_date).count).to eq(1)
      end
    end

    context "com imutabilidade do histórico contábil (RF-006)" do
      it "não altera a transação gerada ao modificar atributos da recorrência" do
        transaction = call_service

        recurrence.update!(
          title: "Novo Valor de Streaming",
          amount: BigDecimal("99.00"),
          payment_method: "debit"
        )

        transaction.reload
        expect(transaction.title).to eq("Assinatura de Streaming")
        expect(transaction.amount).to eq(BigDecimal("55.90"))
        expect(transaction.payment_method).to eq("pix")
      end

      it "não altera nem remove a transação gerada ao aplicar soft_delete! na recorrência" do
        transaction = call_service

        recurrence.soft_delete!

        expect(transaction.reload).to be_persisted
        expect(recurrence.reload.deleted?).to be(true)
        expect(recurrence.active).to be(false)
      end
    end

    context "com guardas de estado (recorrência inativa ou excluída)" do
      context "quando a recorrência está inativa (active: false)" do
        let(:recurrence) { create(:recurrence, user: user, active: false) }

        it "retorna nil e não cria registros" do
          expect(call_service).to be_nil
          expect(Transaction.count).to eq(0)
          expect(RecurrenceExecution.count).to eq(0)
        end
      end

      context "quando a recorrência foi excluída (deleted_at preenchido)" do
        let(:recurrence) { create(:recurrence, user: user, active: false, deleted_at: Time.current) }

        it "retorna nil e não cria registros" do
          expect(call_service).to be_nil
          expect(Transaction.count).to eq(0)
          expect(RecurrenceExecution.count).to eq(0)
        end
      end
    end

    context "quando uma validação inesperada falha na criação da transação" do
      it "não mascara o erro e propaga a exceção ActiveRecord::RecordInvalid" do
        recurrence.title = ""

        expect {
          described_class.call(recurrence: recurrence, target_date: target_date)
        }.to raise_error(ActiveRecord::RecordInvalid)
      end
    end
  end
end
