# frozen_string_literal: true

# == Schema Information
#
# Table name: weekly_review_evidences
# Database name: primary
#
#  id               :bigint           not null, primary key
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  evidence_item_id :bigint           not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  index_weekly_review_evidence_uniqueness            (weekly_review_id,evidence_item_id) UNIQUE
#  index_weekly_review_evidences_on_evidence_item_id  (evidence_item_id)
#  index_weekly_review_evidences_on_weekly_review_id  (weekly_review_id)
#
# Foreign Keys
#
#  fk_rails_...  (evidence_item_id => evidence_items.id)
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class WeeklyReviewEvidence < ApplicationRecord
  belongs_to :weekly_review
  belongs_to :evidence_item

  validates :evidence_item_id, uniqueness: { scope: :weekly_review_id }
  validate :account_matches

  private

  def account_matches
    return if weekly_review.nil? || evidence_item.nil? || weekly_review.account_id == evidence_item.account_id

    errors.add(:evidence_item, "must belong to the same account")
  end
end
