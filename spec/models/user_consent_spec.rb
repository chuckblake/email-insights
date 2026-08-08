require "rails_helper"

# == Schema Information
#
# Table name: user_consents
# Database name: primary
#
#  id           :bigint           not null, primary key
#  consent_type :integer          not null
#  ip_address   :string
#  status       :integer          default(0), not null
#  url          :string
#  user_agent   :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  user_id      :bigint           not null
#
# Indexes
#
#  idx_user_consents_lookup        (user_id,consent_type,created_at)
#  index_user_consents_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe UserConsent, type: :model do
  fixtures :accounts, :users, :user_consents

  describe "enums" do
    it "defines consent_type enum" do
      expect(described_class.consent_types).to eq("terms_of_use" => 0, "privacy_policy" => 1)
    end

    it "defines status enum" do
      expect(described_class.statuses).to eq("accepted" => 0, "rejected" => 1)
    end
  end

  describe "validations" do
    it "requires consent_type" do
      consent = UserConsent.new(consent_type: nil, user: users(:admin_user))
      expect(consent).not_to be_valid
      expect(consent.errors[:consent_type]).to include("can't be blank")
    end
  end

  describe "scopes" do
    it ".accepted returns only accepted consents" do
      expect(UserConsent.accepted).to all(be_accepted)
    end

    it ".for_type filters by consent type" do
      terms = UserConsent.for_type(:terms_of_use)
      expect(terms).to all(be_terms_of_use)
    end

    it ".latest orders by created_at desc" do
      results = UserConsent.latest
      expect(results.first.created_at).to be >= results.last.created_at
    end
  end

  describe "associations" do
    it "belongs to a user" do
      consent = user_consents(:admin_terms)
      expect(consent.user).to eq(users(:admin_user))
    end
  end
end
