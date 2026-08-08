require "rails_helper"

# == Schema Information
#
# Table name: recommendation_decisions
# Database name: primary
#
#  id                     :bigint           not null, primary key
#  action                 :integer          not null
#  decided_at             :datetime         not null
#  feedback               :text
#  judged_new_or_reframed :boolean          default(FALSE), not null
#  pass_reason            :integer
#  review_seconds         :integer          not null
#  sequence               :integer          not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  weekly_review_id       :bigint           not null
#
# Indexes
#
#  idx_on_weekly_review_id_sequence_8a9f27e811         (weekly_review_id,sequence) UNIQUE
#  index_recommendation_decisions_on_weekly_review_id  (weekly_review_id)
#
# Foreign Keys
#
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
RSpec.describe RecommendationDecision, type: :model do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_decisions

  describe "validations" do
    it "requires feedback for Improve" do
      decision = recommendation_decisions(:improve_request)
      decision.feedback = nil

      expect(decision).to be_invalid
      expect(decision.errors[:feedback]).to include("can't be blank")
    end

    it "requires a reason for Pass" do
      decision = recommendation_decisions(:improve_request).dup
      decision.action = :pass
      decision.pass_reason = nil

      expect(decision).to be_invalid
      expect(decision.errors[:pass_reason]).to include("can't be blank")
    end

    it "requires positive review time" do
      decision = recommendation_decisions(:improve_request)
      decision.review_seconds = 0

      expect(decision).to be_invalid
      expect(decision.errors[:review_seconds]).to include("must be greater than 0")
    end
  end
end
