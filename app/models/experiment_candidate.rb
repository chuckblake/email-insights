# frozen_string_literal: true

# == Schema Information
#
# Table name: experiment_candidates
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  alternative_explanation :text             not null
#  audience                :string           not null
#  bounded_change          :text             not null
#  confidence              :integer          not null
#  customer_relevance      :text             not null
#  data                    :jsonb            not null
#  durable_learning        :boolean          default(FALSE), not null
#  duration_or_sample_rule :string           not null
#  evidence_score          :integer          not null
#  expected_effect         :text             not null
#  hypothesis              :text             not null
#  inference               :text             not null
#  kill_condition          :text             not null
#  lifecycle_stage         :string           not null
#  novelty_score           :integer          not null
#  observed                :text             not null
#  position                :integer          not null
#  primary_metric          :string           not null
#  relevance_score         :integer          not null
#  title                   :string           not null
#  trigger                 :text             not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  analysis_run_id         :bigint           not null
#  weekly_review_id        :bigint           not null
#
# Indexes
#
#  index_experiment_candidates_on_analysis_run_id                (analysis_run_id)
#  index_experiment_candidates_on_weekly_review_id               (weekly_review_id)
#  index_experiment_candidates_on_weekly_review_id_and_position  (weekly_review_id,position) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (analysis_run_id => analysis_runs.id)
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class ExperimentCandidate < ApplicationRecord
  include Datable

  data_column :data
  json_data_accessors(exclusions: { default: [] }, guardrails: { default: [] })

  belongs_to :weekly_review
  belongs_to :analysis_run
  has_many :candidate_evidences, dependent: :destroy
  has_many :evidence_items, through: :candidate_evidences

  enum :confidence, { low: 0, medium: 1, high: 2 }, prefix: true

  validates :title, :lifecycle_stage, :observed, :inference, :alternative_explanation,
    :customer_relevance, :hypothesis, :audience, :trigger, :bounded_change,
    :primary_metric, :duration_or_sample_rule, :kill_condition, :expected_effect,
    presence: true
  validates :evidence_score, :novelty_score, :relevance_score, inclusion: { in: 0..2 }
  validates :position, numericality: { only_integer: true, greater_than: 0 },
    uniqueness: { scope: :weekly_review_id }
  validate :analysis_run_matches_review

  def total_score
    evidence_score + novelty_score + relevance_score
  end

  private

  def analysis_run_matches_review
    return if analysis_run.nil? || weekly_review.nil? || analysis_run.weekly_review_id == weekly_review_id

    errors.add(:analysis_run, "must belong to the same weekly review")
  end
end
