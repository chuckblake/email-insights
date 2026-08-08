# frozen_string_literal: true

# == Schema Information
#
# Table name: app_demo_embeddings
# Database name: primary
#
#  id            :bigint           not null, primary key
#  content       :text             not null
#  duration_ms   :integer
#  embedding     :vector(1536)
#  error_message :text
#  label         :string
#  model         :string           default("text-embedding-3-small")
#  status        :string           default("pending")
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#
class AppDemo::Embedding < ApplicationRecord
  self.table_name = "app_demo_embeddings"

  has_neighbors :embedding

  STATUSES = %w[pending processing completed failed].freeze

  validates :content, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :completed, -> { where(status: "completed") }
  scope :recent, -> { order(created_at: :desc).limit(50) }

  def completed? = status == "completed"
  def failed? = status == "failed"
  def processing? = status == "processing"

  # Find the N nearest embeddings to this record.
  # Returns records with a `.neighbor_distance` attribute.
  def find_similar(limit: 5)
    return AppDemo::Embedding.none unless completed? && embedding.present?

    nearest_neighbors(:embedding, distance: :cosine).limit(limit)
  end
end
