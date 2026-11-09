# frozen_string_literal: true

require "rails_helper"

RSpec.describe TelemetryService do
  let(:user) { create(:user) }
  let(:mock_client) { instance_double(PostHog::Client) }

  before do
    allow(described_class).to receive(:client).and_return(mock_client)
  end

  describe ".identify" do
    context "when client is enabled" do
      it "identifies user with distinct_id and sanitized properties" do
        expect(mock_client).to receive(:identify).with(
          distinct_id: user.id.to_s,
          properties: hash_including(
            created_at: user.created_at.iso8601,
            locale: I18n.locale.to_s
          )
        )

        described_class.identify(user)
      end

      it "never sends sensitive credentials like password_digest or email" do
        expect(mock_client).to receive(:identify) do |args|
          expect(args[:properties].keys).not_to include(:email, :password, :password_digest, :tokens)
        end

        described_class.identify(user)
      end

      it "returns nil when user is nil" do
        expect(mock_client).not_to receive(:identify)
        expect(described_class.identify(nil)).to be_nil
      end

      it "implements fail-open policy and logs warning when client raises error" do
        allow(mock_client).to receive(:identify).and_raise(StandardError.new("PostHog network timeout"))
        expect(Rails.logger).to receive(:warn).with(/\[TelemetryService\] identify failed: PostHog network timeout/)

        expect { described_class.identify(user) }.not_to raise_error
      end
    end

    context "when client is disabled" do
      before do
        allow(described_class).to receive(:client).and_return(nil)
      end

      it "does not attempt to identify and returns nil" do
        expect(described_class.identify(user)).to be_nil
      end
    end
  end

  describe ".capture" do
    context "when client is enabled" do
      it "captures event with distinct_id from explicit user" do
        expect(mock_client).to receive(:capture).with(
          distinct_id: user.id.to_s,
          event: "transaction_created",
          properties: hash_including(transaction_type: "expense", payment_method: "pix")
        )

        described_class.capture("transaction_created", { transaction_type: "expense", payment_method: "pix" }, user: user)
      end

      it "captures event with distinct_id from Current.user when user is omitted" do
        Current.user = user

        expect(mock_client).to receive(:capture).with(
          distinct_id: user.id.to_s,
          event: "dashboard_filtered",
          properties: hash_including(period: "month")
        )

        described_class.capture("dashboard_filtered", { period: "month" })
      ensure
        Current.user = nil
      end

      it "captures event with anonymous distinct_id when no user is present" do
        Current.user = nil

        expect(mock_client).to receive(:capture).with(
          distinct_id: "anonymous",
          event: "visitor_viewed",
          properties: {}
        )

        described_class.capture("visitor_viewed")
      end

      it "sanitizes sensitive data like amount, title, password, email from properties" do
        expect(mock_client).to receive(:capture) do |args|
          expect(args[:properties].keys).not_to include(:amount, :title, :password, :email, :description)
          expect(args[:properties][:transaction_type]).to eq("income")
        end

        described_class.capture(
          "transaction_created",
          {
            amount: 1500.00,
            title: "Salário Secreto",
            email: "secret@example.com",
            transaction_type: "income"
          },
          user: user
        )
      end

      it "formats dates and times as ISO8601 strings in properties" do
        date = Date.new(2026, 11, 8)
        expect(mock_client).to receive(:capture).with(
          distinct_id: user.id.to_s,
          event: "custom_event",
          properties: hash_including(date: "2026-11-08")
        )

        described_class.capture("custom_event", { date: date }, user: user)
      end

      it "implements fail-open policy and logs warning when client raises error" do
        allow(mock_client).to receive(:capture).and_raise(StandardError.new("PostHog API unreachable"))
        expect(Rails.logger).to receive(:warn).with(/\[TelemetryService\] capture failed for event 'transaction_created': PostHog API unreachable/)

        expect do
          described_class.capture("transaction_created", { transaction_type: "expense" }, user: user)
        end.not_to raise_error
      end
    end

    context "when client is disabled" do
      before do
        allow(described_class).to receive(:client).and_return(nil)
      end

      it "does not attempt to capture and returns nil" do
        expect(described_class.capture("user_logged_in", {}, user: user)).to be_nil
      end
    end
  end
end
