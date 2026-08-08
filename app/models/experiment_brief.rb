# frozen_string_literal: true

# == Schema Information
#
# Table name: experiment_briefs
# Database name: primary
#
#  id               :bigint           not null, primary key
#  content          :text             not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  index_experiment_briefs_on_weekly_review_id  (weekly_review_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class ExperimentBrief < ApplicationRecord
  belongs_to :weekly_review

  validates :weekly_review_id, uniqueness: true
  validates :content, presence: true
end
