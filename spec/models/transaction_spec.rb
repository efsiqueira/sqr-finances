# frozen_string_literal: true

require "rails_helper"

RSpec.describe Transaction, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:user) }

    it "defines has_one recurrence_execution with dependent nullify" do
      association = described_class.reflect_on_association(:recurrence_execution)
      expect(association.macro).to eq(:has_one)
      expect(association.options[:dependent]).to eq(:nullify)
    end
  end

  describe "validations" do
    subject(:transaction) { build(:transaction) }

    describe "title" do
      it { is_expected.to validate_presence_of(:title) }
      it { is_expected.to validate_length_of(:title).is_at_most(120) }

      it "strips leading and trailing whitespace" do
        transaction = build(:transaction, title: "  Freelance Project  ")
        transaction.validate
        expect(transaction.title).to eq("Freelance Project")
      end
    end

    describe "amount" do
      it { is_expected.to validate_presence_of(:amount) }
      it { is_expected.to validate_numericality_of(:amount).is_greater_than(0) }

      it "is invalid with zero amount" do
        transaction = build(:transaction, amount: 0)
        expect(transaction).not_to be_valid
        expect(transaction.errors[:amount]).to be_present
      end

      it "is invalid with negative amount" do
        transaction = build(:transaction, amount: -15.50)
        expect(transaction).not_to be_valid
        expect(transaction.errors[:amount]).to be_present
      end
    end

    describe "transaction_type" do
      it { is_expected.to validate_presence_of(:transaction_type) }
      it { is_expected.to validate_inclusion_of(:transaction_type).in_array(%w[income expense]) }
    end

    describe "occurred_at" do
      it { is_expected.to validate_presence_of(:occurred_at) }
    end

    describe "payment_method conditional validation" do
      context "when transaction_type is expense" do
        it "is valid with allowed payment methods" do
          %w[pix debit boleto cash].each do |method|
            txn = build(:transaction, :expense, payment_method: method)
            expect(txn).to be_valid
          end
        end

        it "is invalid without payment_method" do
          txn = build(:transaction, :expense, payment_method: nil)
          expect(txn).not_to be_valid
          expect(txn.errors[:payment_method]).to be_present
        end

        it "is invalid with disallowed payment_method" do
          txn = build(:transaction, :expense, payment_method: "crypto")
          expect(txn).not_to be_valid
          expect(txn.errors[:payment_method]).to be_present
        end
      end

      context "when transaction_type is income" do
        it "is valid without payment_method" do
          txn = build(:transaction, :income, payment_method: nil)
          expect(txn).to be_valid
        end

        it "clears payment_method before validation if provided" do
          txn = build(:transaction, :income, payment_method: "pix")
          txn.validate
          expect(txn.payment_method).to be_nil
          expect(txn).to be_valid
        end
      end
    end
  end

  describe "helper methods" do
    it "returns true for income? when income" do
      txn = build(:transaction, :income)
      expect(txn.income?).to be(true)
      expect(txn.expense?).to be(false)
    end

    it "returns true for expense? when expense" do
      txn = build(:transaction, :expense)
      expect(txn.expense?).to be(true)
      expect(txn.income?).to be(false)
    end
  end

  describe "scopes" do
    let(:user) { create(:user) }
    let!(:old_txn) do
      create(:transaction, user: user, occurred_at: 10.days.ago)
    end
    let!(:recent_txn) do
      create(:transaction, user: user, occurred_at: 2.days.ago)
    end
    let!(:today_txn) do
      create(:transaction, user: user, occurred_at: Time.current)
    end

    describe ".chronological" do
      it "orders records by occurred_at descending" do
        expect(user.transactions.chronological.to_a).to eq([ today_txn, recent_txn, old_txn ])
      end
    end

    describe ".in_period" do
      it "filters transactions within the specified date range" do
        results = user.transactions.in_period(3.days.ago.to_date, Time.current.to_date)
        expect(results).to contain_exactly(recent_txn, today_txn)
        expect(results).not_to include(old_txn)
      end
    end

    describe ".filter_by_type" do
      let!(:income_txn) { create(:transaction, :income, user: user, title: "Salário") }
      let!(:expense_txn) { create(:transaction, :expense, user: user, title: "Aluguel", payment_method: "boleto") }

      it "filters only income transactions" do
        expect(user.transactions.filter_by_type("income")).to include(income_txn)
        expect(user.transactions.filter_by_type("income")).not_to include(expense_txn)
      end

      it "filters only expense transactions" do
        expect(user.transactions.filter_by_type("expense")).to include(expense_txn)
        expect(user.transactions.filter_by_type("expense")).not_to include(income_txn)
      end

      it "returns all transactions when type is all, empty or nil" do
        expect(user.transactions.filter_by_type("all")).to include(income_txn, expense_txn)
        expect(user.transactions.filter_by_type("")).to include(income_txn, expense_txn)
        expect(user.transactions.filter_by_type(nil)).to include(income_txn, expense_txn)
      end

      it "ignores invalid types" do
        expect(user.transactions.filter_by_type("unknown")).to include(income_txn, expense_txn)
      end
    end

    describe ".filter_by_payment_method" do
      let!(:pix_txn) { create(:transaction, :expense, user: user, payment_method: "pix") }
      let!(:boleto_txn) { create(:transaction, :expense, user: user, payment_method: "boleto") }
      let!(:cash_txn) { create(:transaction, :expense, user: user, payment_method: "cash") }

      it "filters by specific payment method" do
        expect(user.transactions.filter_by_payment_method("pix")).to contain_exactly(pix_txn)
        expect(user.transactions.filter_by_payment_method("boleto")).to contain_exactly(boleto_txn)
        expect(user.transactions.filter_by_payment_method("cash")).to contain_exactly(cash_txn)
      end

      it "returns all transactions when payment method is all, empty or nil" do
        expect(user.transactions.filter_by_payment_method("all")).to include(pix_txn, boleto_txn, cash_txn)
        expect(user.transactions.filter_by_payment_method("")).to include(pix_txn, boleto_txn, cash_txn)
        expect(user.transactions.filter_by_payment_method(nil)).to include(pix_txn, boleto_txn, cash_txn)
      end
    end

    describe ".search_by_title" do
      let!(:target_txn) { create(:transaction, user: user, title: "Hortifrúti Semanal") }
      let!(:other_txn) { create(:transaction, user: user, title: "Farmácia Central") }
      let!(:special_txn) { create(:transaction, user: user, title: "100% Bonus_Plan") }

      it "matches case-insensitively" do
        expect(user.transactions.search_by_title("hortifrúti")).to contain_exactly(target_txn)
        expect(user.transactions.search_by_title("SEMANAL")).to contain_exactly(target_txn)
      end

      it "handles SQL wildcards as literal text" do
        expect(user.transactions.search_by_title("100%")).to contain_exactly(special_txn)
        expect(user.transactions.search_by_title("Bonus_Plan")).to contain_exactly(special_txn)
      end

      it "returns all records when query is blank or nil" do
        expect(user.transactions.search_by_title("")).to include(target_txn, other_txn, special_txn)
        expect(user.transactions.search_by_title(nil)).to include(target_txn, other_txn, special_txn)
      end
    end

    describe ".sorted_by" do
      let!(:txn_a) { create(:transaction, user: user, title: "Alpha", amount: 100, occurred_at: 3.days.ago) }
      let!(:txn_b) { create(:transaction, user: user, title: "Beta", amount: 500, occurred_at: 1.day.ago) }
      let!(:txn_c) { create(:transaction, user: user, title: "Gamma", amount: 250, occurred_at: 2.days.ago) }

      it "orders by date_desc by default" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("date_desc").to_a).to eq([ txn_b, txn_c, txn_a ])
      end

      it "orders by date_asc" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("date_asc").to_a).to eq([ txn_a, txn_c, txn_b ])
      end

      it "orders by amount_desc" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("amount_desc").to_a).to eq([ txn_b, txn_c, txn_a ])
      end

      it "orders by amount_asc" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("amount_asc").to_a).to eq([ txn_a, txn_c, txn_b ])
      end

      it "orders by title_asc" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("title_asc").to_a).to eq([ txn_a, txn_b, txn_c ])
      end

      it "orders by title_desc" do
        expect(user.transactions.where(id: [ txn_a.id, txn_b.id, txn_c.id ]).sorted_by("title_desc").to_a).to eq([ txn_c, txn_b, txn_a ])
      end
    end

    describe ".filter_and_sort" do
      let!(:item1) { create(:transaction, :income, user: user, title: "Salary Advance", amount: 1000) }
      let!(:item2) { create(:transaction, :expense, user: user, title: "Office Rent", amount: 800, payment_method: "boleto") }
      let!(:item3) { create(:transaction, :expense, user: user, title: "Office Supplies", amount: 200, payment_method: "pix") }

      it "combines filtering and sorting" do
        result = described_class.filter_and_sort(
          user.transactions,
          transaction_type: "expense",
          payment_method: "pix",
          query: "Office",
          sort: "amount_desc"
        )
        expect(result).to contain_exactly(item3)
      end
    end
  end

  describe "PostgreSQL database-level constraints (defense in depth)" do
    let(:user) { create(:user) }

    it "raises ActiveRecord::StatementInvalid when amount <= 0 (chk_positive_amount)" do
      expect {
        build(:transaction, user: user, amount: 0).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_positive_amount/)

      expect {
        build(:transaction, user: user, amount: -50).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_positive_amount/)
    end

    it "raises ActiveRecord::StatementInvalid when transaction_type is invalid (chk_transaction_type or chk_payment_method)" do
      expect {
        build(:transaction, user: user, transaction_type: "transfer").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_payment_method|chk_transaction_type/)
    end

    it "raises ActiveRecord::StatementInvalid when expense has null or invalid payment_method (chk_payment_method)" do
      expect {
        build(:transaction, :expense, user: user, payment_method: nil).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_payment_method/)

      expect {
        build(:transaction, :expense, user: user, payment_method: "crypto").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_payment_method/)
    end

    it "raises ActiveRecord::StatementInvalid when income has payment_method (chk_payment_method)" do
      expect {
        # Bypass ActiveRecord callbacks that clean payment_method:
        ActiveRecord::Base.connection.execute(
          "INSERT INTO transactions (user_id, title, amount, transaction_type, payment_method, occurred_at, created_at, updated_at) " \
          "VALUES (#{user.id}, 'Salário', 1000, 'income', 'pix', NOW(), NOW(), NOW())"
        )
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_payment_method/)
    end

    it "verifies that recurrence_id column does NOT exist in transactions table (ADR-002)" do
      column_names = described_class.column_names
      expect(column_names).not_to include("recurrence_id")
    end
  end
end
