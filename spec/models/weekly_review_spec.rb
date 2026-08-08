require "rails_helper"

# == Schema Information
#
# Table name: weekly_reviews
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  lock_version          :integer          default(0), not null
#  outcome_kind          :integer
#  prepared_at           :datetime
#  reply_code            :string
#  selection_reason      :text
#  status                :integer          default(0), not null
#  week_of               :date             not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :bigint           not null
#  selected_candidate_id :bigint
#
# Indexes
#
#  index_weekly_reviews_on_account_id              (account_id)
#  index_weekly_reviews_on_account_id_and_week_of  (account_id,week_of) UNIQUE
#  index_weekly_reviews_on_reply_code              (reply_code) UNIQUE WHERE (reply_code IS NOT NULL)
#  index_weekly_reviews_on_selected_candidate_id   (selected_candidate_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (selected_candidate_id => experiment_candidates.id)
#
RSpec.describe WeeklyReview, type: :model do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_deliveries, :recommendation_decisions,
    :candidate_revisions, :experiment_briefs, :test_outcomes

  describe "validations" do
    it "requires a unique week within an account" do
      review = weekly_reviews(:ready).dup

      expect(review).to be_invalid
      expect(review.errors[:week_of]).to include("has already been taken")
    end
  end

  describe "#effective_candidate" do
    it "applies the allowed revision without changing the selected candidate" do
      review = weekly_reviews(:ready)

      expect(review.effective_candidate.audience).to eq("Repeat purchasers")
      expect(review.selected_candidate.audience).to eq("New subscribers who have not purchased")
    end
  end

  describe "#terminal_decision" do
    it "returns nil while the latest decision is Improve" do
      expect(weekly_reviews(:ready).terminal_decision).to be_nil
    end
  end

  describe "#decision_open?" do
    it "returns true for an experiment without a terminal decision" do
      expect(weekly_reviews(:ready)).to be_decision_open
    end

    it "returns false for a no-recommendation outcome" do
      expect(weekly_reviews(:quiet)).not_to be_decision_open
    end
  end
end
