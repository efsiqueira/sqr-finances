# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurrenceExecution, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:recurrence) }

    it "belongs to financial_transaction optionally" do
      association = described_class.reflect_on_association(:financial_transaction)
      expect(association.macro).to eq(:belongs_to)
      expect(association.options[:optional]).to be(true)
      expect(association.options[:class_name]).to eq("Transaction")
      expect(association.options[:foreign_key]).to eq(:transaction_id)
    end

    it "allows accessing transaction and transaction_record aliases" do
      execution = create(:recurrence_execution)
      expect(execution.financial_transaction).to be_a(Transaction)
      expect(execution.transaction).to eq(execution.financial_transaction)
      expect(execution.transaction_record).to eq(execution.financial_transaction)
    end
  end

  describe "validations" do
    subject(:execution) { build(:recurrence_execution) }

    describe "scheduled_for" do
      it { is_expected.to validate_presence_of(:scheduled_for) }
      it { is_expected.to validate_uniqueness_of(:scheduled_for).scoped_to(:recurrence_id) }

      it "validates uniqueness of scheduled_for scoped to recurrence_id" do
        existing_execution = create(:recurrence_execution)
        duplicate_execution = build(
          :recurrence_execution,
          recurrence: existing_execution.recurrence,
          scheduled_for: existing_execution.scheduled_for
        )

        expect(duplicate_execution).not_to be_valid
        expect(duplicate_execution.errors[:scheduled_for]).to include(I18n.t("errors.messages.taken"))
      end

      it "allows the same scheduled_for for different recurrences" do
        date = Date.current
        create(:recurrence_execution, scheduled_for: date)
        other_execution = build(:recurrence_execution, scheduled_for: date)

        expect(other_execution).to be_valid
      end

      it "allows different scheduled_for dates for the same recurrence" do
        recurrence = create(:recurrence)
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.current)
        next_execution = build(:recurrence_execution, recurrence: recurrence, scheduled_for: 1.month.from_now.to_date)

        expect(next_execution).to be_valid
      end
    end

    describe "financial_transaction optionality" do
      it "is valid without an associated transaction" do
        execution = build(:recurrence_execution, :without_transaction)
        expect(execution).to be_valid
        expect(execution.transaction_id).to be_nil
      end
    end
  end

  describe "scopes" do
    describe ".chronological" do
      let(:recurrence) { create(:recurrence) }
      let!(:exec_yesterday) do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: 1.day.ago.to_date)
      end
      let!(:exec_tomorrow) do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: 1.day.from_now.to_date)
      end
      let!(:exec_today) do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.current)
      end

      it "orders executions by scheduled_for descending" do
        expect(recurrence.recurrence_executions.chronological).to eq([ exec_tomorrow, exec_today, exec_yesterday ])
      end
    end
  end

  describe "database-level constraints and foreign keys" do
    let(:user) { create(:user) }
    let(:recurrence) { create(:recurrence, user: user) }
    let(:financial_transaction) { create(:transaction, user: user) }

    describe "uq_recurrence_cycle unique constraint" do
      it "raises ActiveRecord::RecordNotUnique on duplicate (recurrence_id, scheduled_for)" do
        create(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.current)

        duplicate = build(:recurrence_execution, recurrence: recurrence, scheduled_for: Date.current)

        expect {
          duplicate.save(validate: false)
        }.to raise_error(ActiveRecord::RecordNotUnique, /uq_recurrence_cycle/)
      end
    end

    describe "ON DELETE SET NULL on transaction foreign key" do
      it "preserves recurrence_execution and sets transaction_id to null when transaction is destroyed" do
        execution = create(
          :recurrence_execution,
          recurrence: recurrence,
          financial_transaction: financial_transaction,
          scheduled_for: Date.current
        )

        expect {
          financial_transaction.destroy!
        }.to change { execution.reload.transaction_id }.from(financial_transaction.id).to(nil)

        expect(described_class.exists?(execution.id)).to be(true)
        expect(execution.financial_transaction).to be_nil
      end

      it "sets transaction_id to null via database cascade when transaction is deleted with SQL delete" do
        execution = create(
          :recurrence_execution,
          recurrence: recurrence,
          financial_transaction: financial_transaction,
          scheduled_for: Date.current
        )

        # Bypass ActiveRecord callbacks to test PostgreSQL foreign key ON DELETE SET NULL
        financial_transaction.delete

        expect(execution.reload.transaction_id).to be_nil
        expect(described_class.exists?(execution.id)).to be(true)
      end
    end

    describe "ON DELETE RESTRICT on recurrence foreign key" do
      it "blocks recurrence.destroy! with ActiveRecord::DeleteRestrictionError" do
        create(
          :recurrence_execution,
          recurrence: recurrence,
          financial_transaction: financial_transaction,
          scheduled_for: Date.current
        )

        expect {
          recurrence.destroy!
        }.to raise_error(ActiveRecord::DeleteRestrictionError)

        expect(Recurrence.exists?(recurrence.id)).to be(true)
      end

      it "blocks direct SQL deletion of recurrence with ActiveRecord::InvalidForeignKey" do
        create(
          :recurrence_execution,
          recurrence: recurrence,
          financial_transaction: financial_transaction,
          scheduled_for: Date.current
        )

        # Bypass ActiveRecord dependent checks to verify PostgreSQL ON DELETE RESTRICT constraint
        expect {
          recurrence.delete
        }.to raise_error(ActiveRecord::InvalidForeignKey, /violates foreign key constraint/)
      end
    end
  end
end
