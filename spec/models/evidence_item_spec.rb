require "rails_helper"

# == Schema Information
#
# Table name: evidence_items
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  captured_at           :datetime         not null
#  collection_method     :integer          not null
#  comparison_url        :string
#  observation           :text             not null
#  retained_until        :date
#  source_url            :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint           not null
#  competitor_program_id :bigint           not null
#
# Indexes
#
#  index_evidence_items_on_account_id                  (account_id)
#  index_evidence_items_on_account_id_and_captured_at  (account_id,captured_at)
#  index_evidence_items_on_competitor_program_id       (competitor_program_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (competitor_program_id => competitor_programs.id)
#
RSpec.describe EvidenceItem, type: :model do
  fixtures :accounts, :competitor_programs, :evidence_items

  describe "validations" do
    it "rejects an unpermissioned collection method" do
      evidence = evidence_items(:welcome_change)

      expect {
        evidence.collection_method = "automated_signup"
      }.to raise_error(ArgumentError, /automated_signup/)
    end

    it "rejects a non-http source URL" do
      evidence = evidence_items(:welcome_change)
      evidence.source_url = "file:///tmp/email.eml"

      expect(evidence).to be_invalid
      expect(evidence.errors[:source_url]).to include("must be an HTTP or HTTPS URL")
    end

    it "rejects a competitor from another account" do
      evidence = evidence_items(:welcome_change)
      evidence.competitor_program = competitor_programs(:other_program)

      expect(evidence).to be_invalid
      expect(evidence.errors[:competitor_program]).to include("must belong to the same account")
    end
  end
end
