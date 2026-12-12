# frozen_string_literal: true

class JourneyEvent < ApplicationRecord
  belongs_to :journey_profile, inverse_of: :events
  has_one :frame, class_name: "JourneyFrame", dependent: :destroy

  enum :kind, %w[email registration browse cart click website gap].index_by(&:itself), validate: true
  validates :subject, :occurred_at, presence: true
  validates :subject, length: { maximum: 250 }
  validates :delivery_digest, presence: true, if: :email?
  after_create_commit :queue_screenshot, if: :email?

  def queue_screenshot
    JourneyScreenshotJob.perform_later(id)
  end
end
