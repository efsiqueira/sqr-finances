# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pagination do
  describe "paging records" do
    let(:user) { create(:user) }

    before do
      30.times do |i|
        create(:transaction, user: user, title: "Transação #{i + 1}", amount: 10 + i, occurred_at: Time.current)
      end
    end

    it "paginates with 25 records per page by default" do
      scope = user.transactions.order(created_at: :asc)
      pagination = described_entry = Pagination.new(scope, page: 1, per_page: 25)

      expect(pagination.total_count).to eq(30)
      expect(pagination.total_pages).to eq(2)
      expect(pagination.records.size).to eq(25)
      expect(pagination.first_page?).to be true
      expect(pagination.last_page?).to be false
      expect(pagination.prev_page).to be_nil
      expect(pagination.next_page).to eq(2)
      expect(pagination.from_record).to eq(1)
      expect(pagination.to_record).to eq(25)
    end

    it "retrieves the second page correctly" do
      scope = user.transactions.order(created_at: :asc)
      pagination = Pagination.new(scope, page: 2, per_page: 25)

      expect(pagination.records.size).to eq(5)
      expect(pagination.first_page?).to be false
      expect(pagination.last_page?).to be true
      expect(pagination.prev_page).to eq(1)
      expect(pagination.next_page).to be_nil
      expect(pagination.from_record).to eq(26)
      expect(pagination.to_record).to eq(30)
    end

    it "handles empty scopes gracefully" do
      empty_scope = user.transactions.none
      pagination = Pagination.new(empty_scope, page: 1, per_page: 25)

      expect(pagination.total_count).to eq(0)
      expect(pagination.total_pages).to eq(1)
      expect(pagination.records).to be_empty
      expect(pagination.from_record).to eq(0)
      expect(pagination.to_record).to eq(0)
    end
  end
end
