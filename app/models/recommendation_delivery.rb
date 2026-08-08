# frozen_string_literal: true

# == Schema Information
#
# Table name: recommendation_deliveries
# Database name: primary
#
#  id               :bigint           not null, primary key
#  enqueued_at      :datetime         not null
#  recipient        :string           not null
#  sequence         :integer          not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  enqueued_by_id   :bigint           not null
#  weekly_review_id :bigint           not null
#
# Indexes
#
#  idx_on_weekly_review_id_sequence_2ef8bfdad6          (weekly_review_id,sequence) UNIQUE
#  index_recommendation_deliveries_on_enqueued_by_id    (enqueued_by_id)
#  index_recommendation_deliveries_on_weekly_review_id  (weekly_review_id)
#
# Foreign Keys
#
#  fk_rails_...  (enqueued_by_id => users.id)
#  fk_rails_...  (weekly_review_id => weekly_reviews.id)
#
class RecommendationDelivery < ApplicationRecord
  belongs_to :weekly_review
  belongs_to :enqueued_by, class_name: "User"

  validates :sequence, inclusion: { in: 1..2 }, uniqueness: { scope: :weekly_review_id }
  validates :recipient, :enqueued_at, presence: true
end
