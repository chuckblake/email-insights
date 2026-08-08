require "rails_helper"

RSpec.describe Searchable, type: :model do
  fixtures :accounts, :users

  describe ".search" do
    it "finds records by partial email match" do
      user = users(:admin_user)
      expect(User.search(user.email_address.split("@").first)).to include(user)
    end

    it "finds records by first name" do
      user = users(:admin_user)
      user.update!(first_name: "UniqueSearchName")
      expect(User.search("UniqueSearchName")).to include(user)
    end

    it "is case-insensitive" do
      user = users(:admin_user)
      expect(User.search(user.email_address.upcase)).to include(user)
    end

    it "searches across multiple columns" do
      user = users(:admin_user)
      user.update!(last_name: "UniqueLastSearch")
      expect(User.search("UniqueLastSearch")).to include(user)
    end

    it "returns all when query is blank" do
      expect(User.search(nil)).to eq(User.all)
      expect(User.search("")).to eq(User.all)
    end

    it "returns empty when no matches" do
      expect(User.search("zzz_nonexistent_zzz")).to be_empty
    end
  end

  describe ".searchable_by" do
    it "rejects unsafe column declarations" do
      model = Class.new(ApplicationRecord) do
        self.table_name = "users"
        include Searchable
      end

      expect {
        model.searchable_by(:"email_address DESC NULLS LAST")
      }.to raise_error(ArgumentError, /Unknown searchable column/)
    end
  end
end
