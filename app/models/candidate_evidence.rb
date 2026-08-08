# frozen_string_literal: true

# == Schema Information
#
# Table name: candidate_evidences
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  evidence_item_id        :bigint           not null
#  experiment_candidate_id :bigint           not null
#
# Indexes
#
#  index_candidate_evidence_uniqueness                   (experiment_candidate_id,evidence_item_id) UNIQUE
#  index_candidate_evidences_on_evidence_item_id         (evidence_item_id)
#  index_candidate_evidences_on_experiment_candidate_id  (experiment_candidate_id)
#
# Foreign Keys
#
#  fk_rails_...  (evidence_item_id => evidence_items.id)
#  fk_rails_...  (experiment_candidate_id => experiment_candidates.id)
#
class CandidateEvidence < ApplicationRecord
  belongs_to :experiment_candidate
  belongs_to :evidence_item

  validates :evidence_item_id, uniqueness: { scope: :experiment_candidate_id }
  validate :evidence_belongs_to_review

  private

  def evidence_belongs_to_review
    return if experiment_candidate.nil? || evidence_item.nil?
    return if experiment_candidate.weekly_review.evidence_item_ids.include?(evidence_item_id)

    errors.add(:evidence_item, "must belong to the weekly review snapshot")
  end
end
