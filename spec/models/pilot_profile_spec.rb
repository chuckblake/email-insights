require "rails_helper"

# == Schema Information
#
# Table name: pilot_profiles
# Database name: primary
#
#  id                   :bigint           not null, primary key
#  asked_to_continue    :boolean          default(FALSE), not null
#  data                 :jsonb            not null
#  lifecycle_lead_email :string           not null
#  paid_or_budgeted     :boolean          default(FALSE), not null
#  status               :integer          default(0), not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#
# Indexes
#
#  index_pilot_profiles_on_account_id  (account_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
RSpec.describe PilotProfile, type: :model do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs

  describe "validations" do
    it "requires a lifecycle lead email" do
      profile = pilot_profiles(:default_profile)
      profile.lifecycle_lead_email = nil

      expect(profile).to be_invalid
      expect(profile.errors[:lifecycle_lead_email]).to include("can't be blank")
    end

    it "requires lifecycle flows" do
      profile = pilot_profiles(:default_profile)
      profile.lifecycle_flows = []

      expect(profile).to be_invalid
      expect(profile.errors[:lifecycle_flows]).to include("can't be blank")
    end
  end

  describe "#ready_for_analysis?" do
    it "returns true with complete context and five active programs" do
      expect(pilot_profiles(:default_profile)).to be_ready_for_analysis
    end

    it "returns false with fewer than five active programs" do
      competitor_programs(:epsilon).update!(active: false)

      expect(pilot_profiles(:default_profile)).not_to be_ready_for_analysis
    end
  end
end
