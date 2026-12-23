# frozen_string_literal: true

require "rails_helper"

RSpec.describe Transactions::BulkActionService, type: :service do
  let!(:user) { create(:user) }
  let!(:other_user) { create(:user) }

  describe ".destroy" do
    let!(:tx1) { create(:transaction, :expense, user: user, title: "Aluguel", amount: 2000, payment_method: "pix") }
    let!(:tx2) { create(:transaction, :income, user: user, title: "Freela", amount: 1500) }
    let!(:tx_keep) { create(:transaction, :expense, user: user, title: "Internet", amount: 120, payment_method: "debit") }
    let!(:other_tx) { create(:transaction, :expense, user: other_user, title: "Segredo", amount: 500, payment_method: "cash") }

    it "deletes selected user transactions and sanitizes duplicate/invalid IDs" do
      result = described_class.destroy(
        user: user,
        transaction_ids: [ tx1.id.to_s, tx1.id, "  #{tx2.id} ", "abc", "-3", "0", nil, "" ]
      )

      expect(result).to be_success
      expect(result.action).to eq(:destroy)
      expect(result.affected_count).to eq(2)
      expect(result.error_key).to be_nil
      expect(Transaction.exists?(tx1.id)).to be(false)
      expect(Transaction.exists?(tx2.id)).to be(false)
      expect(Transaction.exists?(tx_keep.id)).to be(true)
    end

    it "nullifies linked RecurrenceExecution records before deleting transactions" do
      recurrence = create(:recurrence, :expense, user: user)
      execution = create(:recurrence_execution, recurrence: recurrence, financial_transaction: tx1)

      result = described_class.destroy(user: user, transaction_ids: [ tx1.id ])

      expect(result).to be_success
      expect(result.affected_count).to eq(1)
      expect(Transaction.exists?(tx1.id)).to be(false)
      expect(execution.reload.transaction_id).to be_nil
    end

    it "enforces multi-tenant isolation by deleting only Current.user records in a mixed selection" do
      result = described_class.destroy(user: user, transaction_ids: [ tx1.id, other_tx.id ])

      expect(result).to be_success
      expect(result.affected_count).to eq(1)
      expect(Transaction.exists?(tx1.id)).to be(false)
      expect(Transaction.exists?(other_tx.id)).to be(true)
    end

    it "returns :not_found_or_empty when only another user's IDs are provided" do
      result = described_class.destroy(user: user, transaction_ids: [ other_tx.id ])

      expect(result).not_to be_success
      expect(result.error_key).to eq(:not_found_or_empty)
      expect(result.affected_count).to eq(0)
      expect(Transaction.exists?(other_tx.id)).to be(true)
    end

    it "returns :empty_selection when transaction_ids is empty or invalid" do
      result = described_class.destroy(user: user, transaction_ids: [ "", "invalid", "-1", 0, nil ])

      expect(result).not_to be_success
      expect(result.error_key).to eq(:empty_selection)
      expect(result.affected_count).to eq(0)
    end

    it "returns :not_found_or_empty when user is nil" do
      result = described_class.destroy(user: nil, transaction_ids: [ tx1.id ])

      expect(result).not_to be_success
      expect(result.error_key).to eq(:not_found_or_empty)
      expect(Transaction.exists?(tx1.id)).to be(true)
    end
  end

  describe ".update" do
    let!(:expense1) { create(:transaction, :expense, user: user, title: "Mercado", amount: 300, payment_method: "pix") }
    let!(:expense2) { create(:transaction, :expense, user: user, title: "Farmácia", amount: 90, payment_method: "cash") }
    let!(:income1) { create(:transaction, :income, user: user, title: "Salário", amount: 5000) }
    let!(:other_expense) { create(:transaction, :expense, user: other_user, title: "Outro", amount: 400, payment_method: "pix") }

    it "updates selected transactions to income and clears payment_method" do
      result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id, expense2.id ],
        attributes: { transaction_type: "income" }
      )

      expect(result).to be_success
      expect(result.action).to eq(:update)
      expect(result.affected_count).to eq(2)
      expect(result.metadata[:updated_fields]).to eq(%w[transaction_type payment_method])
      expect(result.metadata[:skipped_income_count]).to eq(0)

      expect(expense1.reload).to have_attributes(transaction_type: "income", payment_method: nil)
      expect(expense2.reload).to have_attributes(transaction_type: "income", payment_method: nil)
    end

    it "updates selected transactions to expense when a valid payment_method is provided" do
      result = described_class.update(
        user: user,
        transaction_ids: [ income1.id, expense1.id ],
        attributes: { transaction_type: "expense", payment_method: "boleto" }
      )

      expect(result).to be_success
      expect(result.affected_count).to eq(2)
      expect(result.metadata[:updated_fields]).to eq(%w[transaction_type payment_method])
      expect(result.metadata[:skipped_income_count]).to eq(0)

      expect(income1.reload).to have_attributes(transaction_type: "expense", payment_method: "boleto")
      expect(expense1.reload).to have_attributes(transaction_type: "expense", payment_method: "boleto")
    end

    it "returns :payment_method_required when switching to expense without payment_method" do
      result = described_class.update(
        user: user,
        transaction_ids: [ income1.id ],
        attributes: { transaction_type: "expense" }
      )

      expect(result).not_to be_success
      expect(result.error_key).to eq(:payment_method_required)
      expect(income1.reload.transaction_type).to eq("income")
    end

    it "updates payment_method only on eligible expenses in a mixed selection and reports skipped_income_count" do
      income2 = create(:transaction, :income, user: user, title: "Freela", amount: 800)

      result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id, income1.id, income2.id ],
        attributes: { payment_method: "debit" }
      )

      expect(result).to be_success
      expect(result.affected_count).to eq(1)
      expect(result.metadata[:updated_fields]).to eq(%w[payment_method])
      expect(result.metadata[:skipped_income_count]).to eq(2)

      expect(expense1.reload.payment_method).to eq("debit")
      expect(income1.reload).to have_attributes(transaction_type: "income", payment_method: nil)
      expect(income2.reload).to have_attributes(transaction_type: "income", payment_method: nil)
    end

    it "reports skipped_income_count as 0 when updating payment_method on expenses only" do
      result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id, expense2.id ],
        attributes: { payment_method: "boleto" }
      )

      expect(result).to be_success
      expect(result.affected_count).to eq(2)
      expect(result.metadata[:updated_fields]).to eq(%w[payment_method])
      expect(result.metadata[:skipped_income_count]).to eq(0)
      expect(expense1.reload.payment_method).to eq("boleto")
      expect(expense2.reload.payment_method).to eq("boleto")
    end

    it "returns :no_eligible_expenses when updating payment_method with only income records selected" do
      result = described_class.update(
        user: user,
        transaction_ids: [ income1.id ],
        attributes: { payment_method: "debit" }
      )

      expect(result).not_to be_success
      expect(result.error_key).to eq(:no_eligible_expenses)
      expect(income1.reload.payment_method).to be_nil
    end

    it "rejects empty, unpermitted, or invalid attribute values" do
      empty_result = described_class.update(user: user, transaction_ids: [ expense1.id ], attributes: {})
      unpermitted_result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id ],
        attributes: { title: "Hacked", amount: 1, user_id: other_user.id }
      )
      invalid_type_result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id ],
        attributes: { transaction_type: "transfer" }
      )
      invalid_method_result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id ],
        attributes: { payment_method: "crypto" }
      )

      [ empty_result, unpermitted_result, invalid_type_result, invalid_method_result ].each do |res|
        expect(res).not_to be_success
        expect(res.error_key).to eq(:invalid_attributes)
      end

      expect(expense1.reload).to have_attributes(title: "Mercado", amount: BigDecimal("300.0"), payment_method: "pix")
    end

    it "enforces multi-tenant isolation and never modifies another user's records" do
      mixed_result = described_class.update(
        user: user,
        transaction_ids: [ expense1.id, other_expense.id ],
        attributes: { payment_method: "boleto" }
      )

      expect(mixed_result).to be_success
      expect(mixed_result.affected_count).to eq(1)
      expect(mixed_result.metadata[:skipped_income_count]).to eq(0)
      expect(expense1.reload.payment_method).to eq("boleto")
      expect(other_expense.reload.payment_method).to eq("pix")

      other_only_result = described_class.update(
        user: user,
        transaction_ids: [ other_expense.id ],
        attributes: { payment_method: "cash" }
      )

      expect(other_only_result).not_to be_success
      expect(other_only_result.error_key).to eq(:not_found_or_empty)
      expect(other_expense.reload.payment_method).to eq("pix")
    end
  end
end
