# frozen_string_literal: true

# == Schema Information
#
# Table name: candidate_revisions
# Database name: primary
#
#  id               :bigint           not null, primary key
#  revised_at       :datetime         not null
#  revision_data    :jsonb            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  index_candidate_revisions_on_weekly_review_id  (weekly_review_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class CandidateRevision < ApplicationRecord
  ALLOWED_FIELDS = %w[
    customer_relevance
    hypothesis
    audience
    primary_metric
    duration_or_sample_rule
  ].freeze

  belongs_to :weekly_review

  validates :weekly_review_id, uniqueness: true
  validates :revised_at, presence: true
  validate :changes_are_allowed

  private

  def changes_are_allowed
    invalid_fields = revision_data.keys - ALLOWED_FIELDS
    errors.add(:revision_data, "contains unsupported fields: #{invalid_fields.join(', ')}") if invalid_fields.any?
    errors.add(:revision_data, "must include at least one change") if revision_data.empty?
    errors.add(:revision_data, "must not contain blank values") if revision_data.values.any?(&:blank?)
  end
end
