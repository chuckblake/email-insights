# frozen_string_literal: true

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
class RecommendationDecision < ApplicationRecord
  belongs_to :weekly_review

  enum :action, { approve: 0, improve: 1, pass: 2 }, prefix: true
  enum :pass_reason, {
    irrelevant: 0,
    already_tested: 1,
    low_confidence: 2,
    no_capacity: 3,
    strategically_wrong: 4
  }, prefix: true

  validates :sequence, inclusion: { in: 1..2 }, uniqueness: { scope: :weekly_review_id }
  validates :review_seconds, numericality: { only_integer: true, greater_than: 0 }
  validates :decided_at, presence: true
  validates :feedback, presence: true, if: :action_improve?
  validates :pass_reason, presence: true, if: :action_pass?
  validates :pass_reason, absence: true, unless: :action_pass?
end
