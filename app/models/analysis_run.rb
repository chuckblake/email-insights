# frozen_string_literal: true

# == Schema Information
#
# Table name: analysis_runs
# Database name: primary
#
#  id               :bigint           not null, primary key
#  completed_at     :datetime
#  error_message    :text
#  model            :string           not null
#  response_payload :jsonb            not null
#  started_at       :datetime
#  status           :integer          default(0), not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  initiated_by_id  :bigint           not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  index_analysis_runs_on_initiated_by_id   (initiated_by_id)
#  index_analysis_runs_on_weekly_review_id  (weekly_review_id)
#
# Foreign Keys
#
#  fk_rails_...  (initiated_by_id => users.id)
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class AnalysisRun < ApplicationRecord
  belongs_to :weekly_review
  belongs_to :initiated_by, class_name: "User"
  has_many :experiment_candidates, dependent: :destroy

  enum :status, { queued: 0, running: 1, succeeded: 2, failed: 3 }, prefix: true

  validates :model, presence: true
end
