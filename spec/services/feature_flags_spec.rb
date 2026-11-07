# frozen_string_literal: true

require "rails_helper"

RSpec.describe FeatureFlags do
  let(:user) { create(:user, name: "Flag User") }
  let(:other_user) { create(:user, name: "Other User") }

  after do
    FeatureFlags.all.each { |f| FeatureFlags.remove(f.name) }
    Current.user = nil
  end

  describe ".enabled?" do
    it "returns false for unknown or nil flags" do
      expect(described_class.enabled?(:non_existent_flag)).to be false
      expect(described_class.enabled?(nil)).to be false
      expect(described_class.enabled?("")).to be false
    end

    it "evaluates globally enabled flag" do
      described_class.enable(:global_flag)

      expect(described_class.enabled?(:global_flag)).to be true
      expect(described_class.enabled?(:global_flag, user)).to be true
    end

    it "evaluates globally disabled flag" do
      described_class.enable(:sample_flag)
      described_class.disable(:sample_flag)

      expect(described_class.enabled?(:sample_flag)).to be false
      expect(described_class.enabled?(:sample_flag, user)).to be false
    end

    it "evaluates flag enabled for a specific actor" do
      described_class.enable_actor(:actor_flag, user)

      expect(described_class.enabled?(:actor_flag, user)).to be true
      expect(described_class.enabled?(:actor_flag, other_user)).to be false
      expect(described_class.enabled?(:actor_flag, nil)).to be false
    end

    it "uses Current.user by default if no actor is passed" do
      described_class.enable_actor(:current_user_flag, user)

      Current.user = user
      expect(described_class.enabled?(:current_user_flag)).to be true

      Current.user = other_user
      expect(described_class.enabled?(:current_user_flag)).to be false
    end

    it "handles exceptions gracefully and returns false" do
      allow(Flipper).to receive(:enabled?).and_raise(StandardError, "Database error")

      expect(described_class.enabled?(:any_flag)).to be false
    end
  end

  describe ".enable_percentage_of_actors and .disable_percentage_of_actors" do
    it "sets and removes percentage of actors gate" do
      described_class.enable_percentage_of_actors(:pct_flag, 40)
      feature = described_class.feature(:pct_flag)

      expect(feature.percentage_of_actors_value).to eq(40)

      described_class.disable_percentage_of_actors(:pct_flag)
      expect(feature.percentage_of_actors_value).to eq(0)
    end
  end

  describe ".actors_for" do
    it "returns the User records enrolled as actors" do
      described_class.enable_actor(:actors_test_flag, user)
      described_class.enable_actor(:actors_test_flag, other_user)

      enrolled = described_class.actors_for(:actors_test_flag)
      expect(enrolled).to contain_exactly(user, other_user)
    end

    it "returns an empty collection if no actors are enrolled" do
      described_class.add(:empty_flag)
      expect(described_class.actors_for(:empty_flag)).to be_empty
    end
  end

  describe ".normalize_key" do
    it "downcases, strips whitespace and replaces dashes with underscores" do
      expect(described_class.normalize_key("  My-Special-Feature  ")).to eq("my_special_feature")
      expect(described_class.normalize_key(:symbol_flag)).to eq("symbol_flag")
    end
  end

  describe "Kernel#feature_enabled? integration" do
    it "is available as a helper without requiring explicit includes" do
      described_class.enable(:kernel_test_flag)
      expect(feature_enabled?(:kernel_test_flag)).to be true
    end
  end
end
