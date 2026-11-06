# frozen_string_literal: true

require "rails_helper"

RSpec.describe Recurrence, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:user) }

    it "defines has_many recurrence_executions with dependent restrict_with_exception" do
      association = described_class.reflect_on_association(:recurrence_executions)
      expect(association.macro).to eq(:has_many)
      expect(association.options[:dependent]).to eq(:restrict_with_exception)
    end
  end

  describe "validations" do
    subject(:recurrence) { build(:recurrence) }

    describe "title" do
      it { is_expected.to validate_presence_of(:title) }
      it { is_expected.to validate_length_of(:title).is_at_most(120) }

      it "strips leading and trailing whitespace" do
        rec = build(:recurrence, title: "  Internet Banda Larga  ")
        rec.validate
        expect(rec.title).to eq("Internet Banda Larga")
      end
    end

    describe "amount" do
      it { is_expected.to validate_presence_of(:amount) }
      it { is_expected.to validate_numericality_of(:amount).is_greater_than(0) }

      it "is invalid with zero amount" do
        rec = build(:recurrence, amount: 0)
        expect(rec).not_to be_valid
        expect(rec.errors[:amount]).to be_present
      end

      it "is invalid with negative amount" do
        rec = build(:recurrence, amount: -100.00)
        expect(rec).not_to be_valid
        expect(rec.errors[:amount]).to be_present
      end
    end

    describe "transaction_type" do
      it { is_expected.to validate_presence_of(:transaction_type) }
      it { is_expected.to validate_inclusion_of(:transaction_type).in_array(%w[income expense]) }
    end

    describe "frequency" do
      it { is_expected.to validate_presence_of(:frequency) }
      it { is_expected.to validate_inclusion_of(:frequency).in_array(%w[weekly monthly yearly]) }
    end

    describe "start_date" do
      it { is_expected.to validate_presence_of(:start_date) }
    end

    describe "end_date validation" do
      it "is valid when end_date is nil" do
        rec = build(:recurrence, start_date: Date.current, end_date: nil)
        expect(rec).to be_valid
      end

      it "is valid when end_date is equal to start_date" do
        rec = build(:recurrence, start_date: Date.current, end_date: Date.current)
        expect(rec).to be_valid
      end

      it "is valid when end_date is greater than start_date" do
        rec = build(:recurrence, start_date: Date.current, end_date: 1.month.from_now.to_date)
        expect(rec).to be_valid
      end

      it "is invalid when end_date is earlier than start_date" do
        rec = build(:recurrence, start_date: Date.current, end_date: 1.day.ago.to_date)
        expect(rec).not_to be_valid
        expect(rec.errors[:end_date]).to include("deve ser maior ou igual à data de início")
      end
    end

    describe "payment_method conditional validation" do
      context "when transaction_type is expense" do
        it "is valid with allowed payment methods" do
          %w[pix debit boleto cash].each do |method|
            rec = build(:recurrence, :expense, payment_method: method)
            expect(rec).to be_valid
          end
        end

        it "is invalid without payment_method" do
          rec = build(:recurrence, :expense, payment_method: nil)
          expect(rec).not_to be_valid
          expect(rec.errors[:payment_method]).to be_present
        end

        it "is invalid with disallowed payment_method" do
          rec = build(:recurrence, :expense, payment_method: "crypto")
          expect(rec).not_to be_valid
          expect(rec.errors[:payment_method]).to be_present
        end
      end

      context "when transaction_type is income" do
        it "is valid without payment_method" do
          rec = build(:recurrence, :income, payment_method: nil)
          expect(rec).to be_valid
        end

        it "clears payment_method before validation if provided" do
          rec = build(:recurrence, :income, payment_method: "pix")
          rec.validate
          expect(rec.payment_method).to be_nil
          expect(rec).to be_valid
        end
      end
    end
  end

  describe "helper methods" do
    it "returns true for income? when income" do
      rec = build(:recurrence, :income)
      expect(rec.income?).to be(true)
      expect(rec.expense?).to be(false)
    end

    it "returns true for expense? when expense" do
      rec = build(:recurrence, :expense)
      expect(rec.expense?).to be(true)
      expect(rec.income?).to be(false)
    end

    it "returns true for deleted? when deleted_at is set" do
      rec = build(:recurrence, deleted_at: Time.current)
      expect(rec.deleted?).to be(true)
    end

    it "returns false for deleted? when deleted_at is nil" do
      rec = build(:recurrence, deleted_at: nil)
      expect(rec.deleted?).to be(false)
    end
  end

  describe "scopes and lifecycle" do
    let(:user) { create(:user) }
    let!(:active_rec) do
      create(:recurrence, user: user, active: true, deleted_at: nil)
    end
    let!(:paused_rec) do
      create(:recurrence, user: user, active: false, deleted_at: nil)
    end
    let!(:deleted_rec) do
      create(:recurrence, user: user, active: false, deleted_at: 1.day.ago)
    end

    describe ".not_deleted" do
      it "returns active and paused recurrences where deleted_at is nil" do
        expect(described_class.not_deleted).to contain_exactly(active_rec, paused_rec)
        expect(described_class.not_deleted).not_to include(deleted_rec)
      end
    end

    describe ".active" do
      it "returns only non-deleted active recurrences" do
        expect(described_class.active).to contain_exactly(active_rec)
        expect(described_class.active).not_to include(paused_rec, deleted_rec)
      end
    end

    describe "#soft_delete!" do
      it "sets active to false, deleted_at to current time and removes from not_deleted and active scopes" do
        freeze_time do
          expect { active_rec.soft_delete! }
            .to change(active_rec, :active).from(true).to(false)
            .and change(active_rec, :deleted_at).from(nil).to(Time.current)

          expect(active_rec.reload).to be_deleted
          expect(described_class.not_deleted).not_to include(active_rec)
          expect(described_class.active).not_to include(active_rec)
          expect(described_class.exists?(active_rec.id)).to be(true)
        end
      end
    end
  end

  describe "PostgreSQL database-level constraints (defense in depth)" do
    let(:user) { create(:user) }

    it "raises ActiveRecord::StatementInvalid when amount <= 0 (chk_rec_amount)" do
      expect {
        build(:recurrence, user: user, amount: 0).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_amount/)

      expect {
        build(:recurrence, user: user, amount: -100).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_amount/)
    end

    it "raises ActiveRecord::StatementInvalid when transaction_type is invalid (chk_rec_transaction_type)" do
      expect {
        build(:recurrence, user: user, transaction_type: "transfer").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_transaction_type|chk_rec_payment_method/)
    end

    it "raises ActiveRecord::StatementInvalid when frequency is invalid (chk_rec_frequency)" do
      expect {
        build(:recurrence, user: user, frequency: "daily").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_frequency/)

      expect {
        build(:recurrence, user: user, frequency: "biweekly").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_frequency/)
    end

    it "raises ActiveRecord::StatementInvalid when expense has null or invalid payment_method (chk_rec_payment_method)" do
      expect {
        build(:recurrence, :expense, user: user, payment_method: nil).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_payment_method/)

      expect {
        build(:recurrence, :expense, user: user, payment_method: "crypto").save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_payment_method/)
    end

    it "raises ActiveRecord::StatementInvalid when income has payment_method (chk_rec_payment_method)" do
      expect {
        ActiveRecord::Base.connection.execute(
          "INSERT INTO recurrences (user_id, title, amount, transaction_type, payment_method, frequency, start_date, active, created_at, updated_at) " \
          "VALUES (#{user.id}, 'Salário', 1000, 'income', 'pix', 'monthly', CURRENT_DATE, true, NOW(), NOW())"
        )
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_payment_method/)
    end

    it "raises ActiveRecord::StatementInvalid when end_date < start_date (chk_rec_dates)" do
      expect {
        build(:recurrence, user: user, start_date: Date.current, end_date: 1.day.ago.to_date).save(validate: false)
      }.to raise_error(ActiveRecord::StatementInvalid, /chk_rec_dates/)
    end
  end
end
