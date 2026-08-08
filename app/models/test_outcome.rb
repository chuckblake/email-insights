# frozen_string_literal: true

# == Schema Information
#
# Table name: test_outcomes
# Database name: primary
#
#  id               :bigint           not null, primary key
#  notes            :text             not null
#  recorded_at      :datetime         not null
#  result           :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  index_test_outcomes_on_weekly_review_id  (weekly_review_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class TestOutcome < ApplicationRecord
  belongs_to :weekly_review

  validates :weekly_review_id, uniqueness: true
  validates :result, :notes, :recorded_at, presence: true
end
