require "rails_helper"

RSpec.describe Filterable, type: :model do
  fixtures :accounts, :users

  describe ":enum filter" do
    it "filters by single value" do
      result = User.filter_by(roles: ["admin"])
      expect(result).to all(have_attributes(role: "admin"))
    end

    it "filters by multiple values" do
      result = User.filter_by(roles: ["admin", "user"])
      result.each { |u| expect(%w[admin user]).to include(u.role) }
    end

    it "returns all when param is blank" do
      expect(User.filter_by(roles: [])).to eq(User.all)
      expect(User.filter_by(roles: nil)).to eq(User.all)
      expect(User.filter_by(roles: [""])).to eq(User.all)
    end
  end

  describe ":boolean filter" do
    # User has filterable_by staff: :boolean

    it "filters by true" do
      result = User.filter_by(staff: "true")
      expect(result).to match_array(User.where(staff: true))
      expect(result).to include(users(:admin_user))
    end

    it "filters by false" do
      result = User.filter_by(staff: "false")
      result.each { |u| expect(u.staff?).to be false }
    end

    it "returns all when param is blank" do
      expect(User.filter_by(staff: nil)).to eq(User.all)
      expect(User.filter_by(staff: "")).to eq(User.all)
    end
  end

  describe ":date_range filter" do
    it "filters by 'today'" do
      result = User.filter_by(date_range: "today")
      result.each { |u| expect(u.created_at).to be >= Date.current.beginning_of_day }
    end

    it "filters by 'week'" do
      result = User.filter_by(date_range: "week")
      result.each { |u| expect(u.created_at).to be >= 1.week.ago }
    end

    it "returns all for unknown range key" do
      expect(User.filter_by(date_range: "unknown")).to eq(User.all)
    end

    it "returns all when param is blank" do
      expect(User.filter_by(date_range: nil)).to eq(User.all)
      expect(User.filter_by(date_range: "")).to eq(User.all)
    end
  end

  describe ":scope filter" do
    # User has filterable_by confirmation: :scope
    # with a filter_by_confirmation scope that handles "confirmed"/"unconfirmed"

    it "delegates to the model scope" do
      result = User.filter_by(confirmation: "confirmed")
      result.each { |u| expect(u.confirmed_at).to be_present }
    end

    it "filters by unconfirmed" do
      result = User.filter_by(confirmation: "unconfirmed")
      result.each { |u| expect(u.confirmed_at).to be_nil }
    end

    it "returns all when param is blank" do
      expect(User.filter_by(confirmation: nil)).to eq(User.all)
      expect(User.filter_by(confirmation: "")).to eq(User.all)
    end
  end

  describe ".filter_by with multiple filters" do
    it "combines filters with AND" do
      result = User.filter_by(roles: ["user"], date_range: "quarter")
      expect(result).to all(have_attributes(role: "user"))
      result.each { |u| expect(u.created_at).to be >= 3.months.ago }
    end
  end

  describe ".filter_by with empty/nil params" do
    it "returns all for empty hash" do
      expect(User.filter_by({})).to eq(User.all)
    end

    it "returns all for nil" do
      expect(User.filter_by(nil)).to eq(User.all)
    end
  end

  describe ".filterable_by" do
    it "rejects unsafe column declarations" do
      model = Class.new(ApplicationRecord) do
        self.table_name = "users"
        include Filterable
      end

      expect {
        model.filterable_by(:"role DESC NULLS LAST" => :enum)
      }.to raise_error(ArgumentError, /Unknown filterable column/)
    end
  end
end
