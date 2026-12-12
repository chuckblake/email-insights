# frozen_string_literal: true

class JourneyScreenshotJob < ApplicationJob
  limits_concurrency to: 1, key: ->(id) { "journey-frame-#{id}" }, duration: 5.minutes
  retry_on StandardError, wait: :polynomially_longer, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(id)
    Journeys::Capture.call(JourneyEvent.find(id))
  end
end
