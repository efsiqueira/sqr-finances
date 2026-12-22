# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationController do
  subject(:controller_instance) { described_class.new }

  describe "#active_recurrences_count" do
    let(:user) { create(:user) }
    let(:other_user) { create(:user) }

    it "is exposed as a view helper_method across controllers" do
      expect(described_class._helper_methods).to include(:active_recurrences_count)
      expect(DashboardController._helper_methods).to include(:active_recurrences_count)
      expect(RecurrencesController._helper_methods).to include(:active_recurrences_count)
      expect(Admin::DashboardController._helper_methods).to include(:active_recurrences_count)
    end

    it "returns 0 without querying the database when Current.user is nil" do
      sql_queries = []
      callback = ->(_name, _start, _finish, _id, payload) do
        sql_queries << payload[:sql] if payload[:sql].start_with?("SELECT")
      end

      Current.set(user: nil) do
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          expect(controller_instance.send(:active_recurrences_count)).to eq(0)
        end
      end

      expect(sql_queries).to be_empty
    end

    it "counts only active, non-deleted recurrences belonging to Current.user" do
      create(:recurrence, :income, user: user, active: true, deleted_at: nil)
      create(:recurrence, :expense, user: user, active: true, deleted_at: nil)
      create(:recurrence, :expense, user: user, active: false, deleted_at: nil)
      create(:recurrence, :expense, user: user, active: true, deleted_at: Time.current)
      create(:recurrence, :income, user: other_user, active: true, deleted_at: nil)

      Current.set(user: user) do
        expect(controller_instance.send(:active_recurrences_count)).to eq(2)
      end
    end

    it "memoizes the count per request to avoid repeated SQL queries (even when count is 0)" do
      sql_queries = []
      callback = ->(_name, _start, _finish, _id, payload) do
        next if payload[:name] == "SCHEMA" || payload[:cached]

        sql_queries << payload[:sql] if payload[:sql].start_with?("SELECT")
      end

      Current.set(user: user) do
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          3.times do
            expect(controller_instance.send(:active_recurrences_count)).to eq(0)
          end
        end
      end

      expect(sql_queries.size).to eq(1)
    end
  end
end
