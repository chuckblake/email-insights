# frozen_string_literal: true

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
class WeeklyReview < ApplicationRecord
  belongs_to :account
  belongs_to :selected_candidate, class_name: "ExperimentCandidate", optional: true
  has_many :weekly_review_evidences, dependent: :destroy
  has_many :evidence_items, through: :weekly_review_evidences
  has_many :analysis_runs, dependent: :destroy
  has_many :experiment_candidates, dependent: :destroy
  has_many :recommendation_deliveries, -> { order(:sequence) }, dependent: :destroy
  has_many :recommendation_decisions, -> { order(:sequence) }, dependent: :destroy
  has_one :candidate_revision, dependent: :destroy
  has_one :experiment_brief, dependent: :destroy
  has_one :test_outcome, dependent: :destroy

  enum :status, {
    collecting: 0,
    analyzing: 1,
    review_ready: 2,
    qualified: 3,
    delivery_enqueued: 4,
    decided: 5,
    failed: 6
  }, prefix: true
  enum :outcome_kind, { experiment: 0, no_recommendation: 1 }, prefix: true

  validates :week_of, presence: true, uniqueness: { scope: :account_id }

  def effective_candidate
    return unless selected_candidate
    return selected_candidate unless candidate_revision

    selected_candidate.dup.tap do |candidate|
      candidate_revision.revision_data.each do |attribute, value|
        candidate.public_send("#{attribute}=", value)
      end
    end
  end

  def terminal_decision
    recommendation_decisions.where(action: [:approve, :pass]).last
  end

  def decision_open?
    outcome_kind_experiment? && terminal_decision.nil?
  end
end
