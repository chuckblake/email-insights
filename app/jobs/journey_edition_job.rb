# frozen_string_literal: true

class JourneyEditionJob < ApplicationJob
  self.enqueue_after_transaction_commit = true
  limits_concurrency to: 1, key: ->(id) { "journey-edition-#{id}" }, duration: 30.minutes
  retry_on Ai::RateLimitError, Ai::TimeoutError, Ai::ConnectionError,
    wait: :polynomially_longer, attempts: 3 do |job, _error|
    job.mark_failed
  end

  def perform(id)
    report = JourneyReport.find(id)
    return unless report.generating?

    start = report.updated_at
    edition = Journeys::Edition.build(report)
    report.with_lock do
      report.update!(status: :draft, edition: edition) if report.generating? && report.updated_at == start
    end
  rescue Ai::RateLimitError, Ai::TimeoutError, Ai::ConnectionError
    raise
  rescue StandardError
    mark_failed
    raise
  end

  def mark_failed
    report = JourneyReport.generating.find_by(id: arguments.first)
    report&.with_lock { report.update!(status: :failed) if report.generating? }
  end
end
