# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Lograge Configuration" do
  let(:custom_options_proc) { Rails.application.config.lograge.custom_options }

  it "configures custom_options lambda extracting request_id, user_id, ip and sanitized params" do
    expect(custom_options_proc).to be_present

    event = double(
      "event",
      payload: {
        request_id: "req-12345",
        user_id: 42,
        ip: "192.168.1.1",
        params: {
          "controller" => "sessions",
          "action" => "create",
          "login" => "user@example.com",
          "password" => "secret123",
          "remember_me" => "1"
        }
      }
    )

    custom = custom_options_proc.call(event)

    expect(custom[:request_id]).to eq("req-12345")
    expect(custom[:user_id]).to eq(42)
    expect(custom[:ip]).to eq("192.168.1.1")
    expect(custom[:params]["password"]).to eq("[FILTERED]")
    expect(custom[:params]["login"]).to eq("user@example.com")
    expect(custom[:params]).not_to have_key("controller")
    expect(custom[:params]).not_to have_key("action")
  end

  describe ApplicationController, type: :controller do
    controller do
      def index
        render plain: "ok"
      end
    end

    let(:user) { create(:user) }

    it "appends user_id, request_id, and ip to lograge payload" do
      Current.user = user
      request.set_header("action_dispatch.request_id", "test-uuid-123")

      payload = {}
      @controller.send(:append_info_to_payload, payload)

      expect(payload[:user_id]).to eq(user.id)
      expect(payload[:request_id]).to eq("test-uuid-123")
      expect(payload[:ip]).to be_present
    ensure
      Current.user = nil
    end

    it "sets user_id to nil when unauthenticated" do
      Current.user = nil

      payload = {}
      @controller.send(:append_info_to_payload, payload)

      expect(payload[:user_id]).to be_nil
    end
  end
end
