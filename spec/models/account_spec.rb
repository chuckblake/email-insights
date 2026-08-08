require "rails_helper"

# == Schema Information
#
# Table name: accounts
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  name                    :string           not null
#  subscription_expires_at :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
RSpec.describe Account, type: :model do
  fixtures :accounts, :users

  describe "validations" do
    it "requires a name" do
      account = Account.new(name: nil)
      expect(account).not_to be_valid
      expect(account.errors[:name]).to include("can't be blank")
    end
  end

  describe "#paid?" do
    it "returns true when subscription is active" do
      account = accounts(:default_account)
      account.update!(subscription_expires_at: 30.days.from_now)
      expect(account).to be_paid
    end

    it "returns false when subscription is expired" do
      account = accounts(:default_account)
      account.update!(subscription_expires_at: 1.day.ago)
      expect(account).not_to be_paid
    end

    it "returns false when no subscription exists" do
      account = accounts(:default_account)
      account.update!(subscription_expires_at: nil)
      expect(account).not_to be_paid
    end
  end

  describe "#subscription_expired?" do
    it "returns true when subscription_expires_at is in the past" do
      account = accounts(:default_account)
      account.update!(subscription_expires_at: 1.day.ago)
      expect(account).to be_subscription_expired
    end
  end

  describe "#days_until_expiry" do
    it "returns positive days for active subscription" do
      freeze_time do
        account = accounts(:default_account)
        account.update!(subscription_expires_at: 10.days.from_now)
        expect(account.days_until_expiry).to eq(10)
      end
    end
  end

  describe "destroying" do
    it "refuses to destroy an account that still has users" do
      account = accounts(:default_account)

      expect { account.destroy }.not_to change(User, :count)
      expect(account.errors[:base]).to be_present
      expect(Account.exists?(account.id)).to be(true)
    end

    it "destroys an account with no users" do
      account = Account.create!(name: "Empty Co")

      expect(account.destroy).to be_truthy
    end
  end
end
