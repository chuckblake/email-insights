require "rails_helper"

RSpec.describe Sortable, type: :model do
  fixtures :accounts, :users

  describe ".sort_state" do
    it "returns the declared default when params are blank" do
      expect(User.sort_state(nil)).to eq(column: "created_at", direction: "desc")
    end

    it "falls back to the default column when the requested sort is invalid" do
      expect(User.sort_state(sort: "email_address DESC NULLS LAST", direction: "asc"))
        .to eq(column: "created_at", direction: "asc")
    end

    it "falls back to the default direction when the requested direction is invalid" do
      expect(User.sort_state(sort: "email_address", direction: "desc NULLS LAST"))
        .to eq(column: "email_address", direction: "desc")
    end
  end

  describe ".sorted_by" do
    it "sorts by a declared model column" do
      expect(Account.sorted_by(sort: "name", direction: "asc").pluck(:name))
        .to eq(["Other Company", "Test Company"])
    end

    it "sorts by a declared association column" do
      expect(User.sorted_by(sort: "account_name", direction: "asc").first)
        .to eq(users(:other_account_user))
    end

    it "delegates custom sorts to the declared model scope" do
      expect(Account.sorted_by(sort: "users_count", direction: "desc").first)
        .to eq(accounts(:default_account))
    end
  end

  describe ".sortable_by" do
    it "rejects unsafe column declarations" do
      model = Class.new(ApplicationRecord) do
        self.table_name = "users"
        include Sortable
      end

      expect {
        model.sortable_by(:"email_address DESC NULLS LAST", default: { column: :id, direction: :asc })
      }.to raise_error(ArgumentError, /Unknown sortable column/)
    end
  end
end
