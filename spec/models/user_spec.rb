# frozen_string_literal: true

require "rails_helper"

RSpec.describe User, type: :model do
  subject(:user) { build(:user) }

  describe "schema & ADR-001 compliance" do
    it "does not include any static balance columns" do
      expect(described_class.column_names).not_to include("balance", "current_balance")
    end
  end

  describe "associations" do
    it "defines has_many transactions with dependent destroy" do
      association = described_class.reflect_on_association(:transactions)
      expect(association.macro).to eq(:has_many)
      expect(association.options[:dependent]).to eq(:destroy)
    end

    it "defines has_many recurrences with dependent destroy" do
      association = described_class.reflect_on_association(:recurrences)
      expect(association.macro).to eq(:has_many)
      expect(association.options[:dependent]).to eq(:destroy)
    end

    it "defines belongs_to plan as optional" do
      association = described_class.reflect_on_association(:plan)
      expect(association.macro).to eq(:belongs_to)
      expect(association.options[:optional]).to be true
    end
  end

  describe "validations" do
    it { is_expected.to have_secure_password }

    describe "name" do
      it { is_expected.to validate_presence_of(:name) }
      it { is_expected.to validate_length_of(:name).is_at_most(150) }
    end

    describe "username" do
      it { is_expected.to validate_presence_of(:username) }
      it { is_expected.to validate_length_of(:username).is_at_least(3).is_at_most(50) }

      it "validates uniqueness case-insensitively" do
        create(:user, username: "valid.user_1")
        duplicate = build(:user, username: "VALID.USER_1")
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:username]).to include(I18n.t("errors.messages.taken"))
      end

      it "accepts valid characters (letters, numbers, dot, underscore)" do
        valid_usernames = %w[john.doe john_doe user123 456user a.b_c]
        valid_usernames.each do |valid_username|
          user.username = valid_username
          user.valid?
          expect(user.errors[:username]).to be_empty
        end
      end

      it "rejects invalid characters" do
        invalid_usernames = [ "john doe", "user@name", "user!", "user#name", "user-name" ]
        invalid_usernames.each do |invalid_username|
          user.username = invalid_username
          expect(user).not_to be_valid
          expect(user.errors[:username]).to include("permite apenas letras, números, ponto e sublinhado")
        end
      end
    end

    describe "email" do
      it { is_expected.to validate_presence_of(:email) }
      it { is_expected.to validate_length_of(:email).is_at_most(255) }

      it "validates uniqueness case-insensitively" do
        create(:user, email: "ada@sqrfinance.dev")
        duplicate = build(:user, email: "ADA@sqrfinance.dev")
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:email]).to include(I18n.t("errors.messages.taken"))
      end

      it "accepts valid email formats" do
        valid_emails = %w[user@example.com first.last@sub.domain.org user+tag@domain.co]
        valid_emails.each do |valid_email|
          user.email = valid_email
          user.valid?
          expect(user.errors[:email]).to be_empty
        end
      end

      it "rejects invalid email formats" do
        invalid_emails = [ "invalid_email", "user@", "@domain.com", "user@@domain.com", "user name@domain.com" ]
        invalid_emails.each do |invalid_email|
          user.email = invalid_email
          expect(user).not_to be_valid
          expect(user.errors[:email]).to be_present
        end
      end
    end

    describe "password" do
      it "allows updating user attributes without re-specifying password" do
        persisted_user = create(:user)
        expect(persisted_user.update(name: "New Name")).to be(true)
      end

      context "when in local/development environment (simplified policy)" do
        it { is_expected.to validate_length_of(:password).is_at_least(8) }

        it "accepts passwords with 8+ characters without uppercase or special character" do
          user.password = "simplesenha1"
          user.password_confirmation = "simplesenha1"
          user.valid?
          expect(user.errors[:password]).to be_empty
        end

        it "rejects passwords with less than 8 characters" do
          user.password = "curta"
          user.password_confirmation = "curta"
          expect(user).not_to be_valid
          expect(user.errors[:password]).to include("é muito curto (mínimo: 8 caracteres)")
        end
      end

      context "when strong password policy is enabled (production)" do
        before do
          allow(Rails.env).to receive(:production?).and_return(true)
        end

        it "accepts passwords meeting all complexity requirements (10+ chars, uppercase, special)" do
          user.password = "FortePass123!"
          user.password_confirmation = "FortePass123!"
          user.valid?
          expect(user.errors[:password]).to be_empty
        end

        it "rejects passwords with less than 10 characters" do
          user.password = "Pass123!"
          user.password_confirmation = "Pass123!"
          expect(user).not_to be_valid
          expect(user.errors[:password]).to include(
            "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial"
          )
        end

        it "rejects passwords without an uppercase letter" do
          user.password = "senhaforte123!"
          user.password_confirmation = "senhaforte123!"
          expect(user).not_to be_valid
          expect(user.errors[:password]).to include(
            "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial"
          )
        end

        it "rejects passwords without a special character" do
          user.password = "SenhaForte1234"
          user.password_confirmation = "SenhaForte1234"
          expect(user).not_to be_valid
          expect(user.errors[:password]).to include(
            "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial"
          )
        end
      end

      describe ".strong_password_required?" do
        it "returns false in development environment" do
          allow(Rails.env).to receive(:development?).and_return(true)
          allow(Rails.env).to receive(:production?).and_return(false)
          expect(described_class.strong_password_required?).to be(false)
        end

        it "returns true in production environment" do
          allow(Rails.env).to receive(:development?).and_return(false)
          allow(Rails.env).to receive(:production?).and_return(true)
          expect(described_class.strong_password_required?).to be(true)
        end
      end
    end
  end

  describe "normalizations" do
    it "normalizes email by stripping whitespace and downcasing" do
      user = create(:user, email: "  ADA.Lovelace@SQRFinance.DEV  ")
      expect(user.email).to eq("ada.lovelace@sqrfinance.dev")
    end

    it "normalizes username by stripping whitespace and downcasing" do
      user = create(:user, username: "  Ada_Lovelace.01  ")
      expect(user.username).to eq("ada_lovelace.01")
    end

    it "normalizes name by stripping whitespace" do
      user = create(:user, name: "   Ada Lovelace   ")
      expect(user.name).to eq("Ada Lovelace")
    end
  end

  describe "database unique constraints" do
    it "raises ActiveRecord::RecordNotUnique on duplicate username when bypassing validation" do
      create(:user, username: "unique_user")
      duplicate = build(:user, username: "unique_user")

      expect do
        duplicate.save(validate: false)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "raises ActiveRecord::RecordNotUnique on duplicate email when bypassing validation" do
      create(:user, email: "unique@sqrfinance.dev")
      duplicate = build(:user, email: "unique@sqrfinance.dev")

      expect do
        duplicate.save(validate: false)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe ".authenticate_by_login" do
    let!(:existing_user) do
      create(:user,
             username: "ada_lovelace",
             email: "ada@sqrfinance.dev",
             password: "Password123!",
             password_confirmation: "Password123!")
    end

    context "when authenticating by email" do
      it "returns the user when email and password match" do
        result = described_class.authenticate_by_login("ada@sqrfinance.dev", "Password123!")
        expect(result).to eq(existing_user)
      end

      it "is case-insensitive and trims whitespace" do
        result = described_class.authenticate_by_login("  ADA@sqrfinance.dev  ", "Password123!")
        expect(result).to eq(existing_user)
      end
    end

    context "when authenticating by username" do
      it "returns the user when username and password match" do
        result = described_class.authenticate_by_login("ada_lovelace", "Password123!")
        expect(result).to eq(existing_user)
      end

      it "is case-insensitive and trims whitespace" do
        result = described_class.authenticate_by_login("  ADA_LOVELACE  ", "Password123!")
        expect(result).to eq(existing_user)
      end
    end

    context "when authentication fails" do
      it "returns nil when password is incorrect" do
        result = described_class.authenticate_by_login("ada_lovelace", "WrongPass999!")
        expect(result).to be_nil
      end

      it "returns nil when login does not exist" do
        result = described_class.authenticate_by_login("non_existent_user", "Password123!")
        expect(result).to be_nil
      end

      it "returns nil when login is blank" do
        expect(described_class.authenticate_by_login("", "Password123!")).to be_nil
        expect(described_class.authenticate_by_login(nil, "Password123!")).to be_nil
        expect(described_class.authenticate_by_login("   ", "Password123!")).to be_nil
      end

      it "returns nil when password is blank" do
        expect(described_class.authenticate_by_login("ada_lovelace", "")).to be_nil
        expect(described_class.authenticate_by_login("ada_lovelace", nil)).to be_nil
      end
    end
  end

  describe "#initials" do
    it "returns first and last name initials" do
      expect(build(:user, name: "John Doe").initials).to eq("JD")
      expect(build(:user, name: "Mary Ferg").initials).to eq("MF")
      expect(build(:user, name: "Carlos Eduardo de Souza").initials).to eq("CS")
    end

    it "returns single initial for single name" do
      expect(build(:user, name: "Pedro").initials).to eq("P")
    end

    it "handles whitespace and returns uppercase" do
      expect(build(:user, name: "  ana silva  ").initials).to eq("AS")
    end

    it "returns empty string when name is blank" do
      expect(build(:user, name: "").initials).to eq("")
    end
  end

  describe "Subscription Plans & Feature Flags" do
    let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
    let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }

    describe "default plan assignment" do
      it "automatically assigns default free plan on create if plan is nil" do
        new_user = create(:user, plan: nil)
        expect(new_user.plan).to eq(free_plan)
      end

      it "respects explicitly assigned plan on create" do
        new_user = create(:user, plan: pro_plan)
        expect(new_user.plan).to eq(pro_plan)
      end
    end

    describe "#plan" do
      it "returns assigned plan" do
        user = build(:user, plan: pro_plan)
        expect(user.plan).to eq(pro_plan)
      end

      it "falls back to default plan if plan_id is nil" do
        user = build(:user)
        user.plan_id = nil
        expect(user.plan).to eq(free_plan)
      end
    end

    describe "#can_use_feature?" do
      it "returns false for unknown feature keys" do
        user = build(:user, plan: pro_plan)
        expect(user.can_use_feature?(:unknown_feature)).to be false
        expect(user.can_use_feature?("some_other_thing")).to be false
      end

      it "uses plan default features when no custom override is set" do
        free_user = build(:user, plan: free_plan, custom_features: {})
        pro_user = build(:user, plan: pro_plan, custom_features: {})

        expect(free_user.can_use_feature?(:recurrences)).to be false
        expect(free_user.can_use_feature?(:advanced_charts)).to be false

        expect(pro_user.can_use_feature?(:recurrences)).to be true
        expect(pro_user.can_use_feature?(:advanced_charts)).to be true
        expect(pro_user.can_use_feature?(:unlimited_transactions)).to be false
      end

      it "allows overriding a plan feature to true for a free user" do
        user = build(:user, plan: free_plan, custom_features: { "recurrences" => true })
        expect(user.can_use_feature?(:recurrences)).to be true
        expect(user.can_use_feature?(:advanced_charts)).to be false
      end

      it "allows overriding a plan feature to false for a pro user" do
        user = build(:user, plan: pro_plan, custom_features: { "recurrences" => false })
        expect(user.can_use_feature?(:recurrences)).to be false
        expect(user.can_use_feature?(:advanced_charts)).to be true
      end
    end

    describe "#custom_features=" do
      it "accepts an array of feature strings" do
        user = build(:user)
        user.custom_features = %w[recurrences export_reports]
        expect(user.can_use_feature?(:recurrences)).to be true
        expect(user.can_use_feature?(:export_reports)).to be true
        expect(user.can_use_feature?(:advanced_charts)).to be false
      end

      it "accepts a hash with truthy/falsy values and ignores unknown keys" do
        user = build(:user)
        user.custom_features = { "recurrences" => "1", "advanced_charts" => "0", "hacker_feature" => true }
        expect(user.custom_features).to eq({ "recurrences" => true, "advanced_charts" => false })
      end

      it "clears overrides when set to blank or nil" do
        user = build(:user, custom_features: { "recurrences" => true })
        user.custom_features = nil
        expect(user.custom_features).to eq({})
        expect(user.custom_features_override?).to be false
      end
    end

    describe "#custom_features_override?" do
      it "returns true when custom_features has entries" do
        user = build(:user, custom_features: { "recurrences" => true })
        expect(user.custom_features_override?).to be true
      end

      it "returns false when custom_features is empty" do
        user = build(:user, custom_features: {})
        expect(user.custom_features_override?).to be false
      end
    end
  end

describe "Billing Subscriptions & Plan Change Logs" do
  let!(:free_plan) { Plan.find_by(key: "free") || create(:plan, :free) }
  let!(:pro_plan) { Plan.find_by(key: "pro") || create(:plan, :pro) }

  it "automatically creates an active manual initial subscription on create" do
    created = create(:user, plan: pro_plan)

    expect(created.active_subscription).to be_present
    expect(created.active_subscription.plan).to eq(pro_plan)
    expect(created.active_subscription.status).to eq("active")
    expect(created.active_subscription.provider).to eq("manual")
  end

  it "destroys user cleanly even when user has subscriptions and readonly plan_change_logs" do
    target = create(:user, plan: free_plan)
    admin = create(:user, :admin, plan: free_plan)

    Billing::ChangePlanService.call(
      user: target,
      target_plan: pro_plan,
      actor: admin,
      source: "admin",
      reason: "Teste de remoção de conta"
    )

    expect { target.destroy! }.not_to raise_error
    expect(Subscription.where(user_id: target.id)).to be_empty
    expect(PlanChangeLog.where(user_id: target.id)).to be_empty
  end
end
end
