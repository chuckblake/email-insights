# frozen_string_literal: true

class WeeklyExperimentAnalysisJob < ApplicationJob
  limits_concurrency to: 1,
    key: ->(_account_id, weekly_review_id, *) { "weekly_review_#{weekly_review_id}" },
    duration: 30.minutes

  retry_on Ai::RateLimitError, wait: :polynomially_longer, attempts: 3
  retry_on Ai::TimeoutError, wait: :polynomially_longer, attempts: 3
  retry_on Ai::ConnectionError, wait: :polynomially_longer, attempts: 3

  def perform(account_id, weekly_review_id, initiated_by_id)
    account = Account.find(account_id)
    review = account.weekly_reviews.find(weekly_review_id)
    initiated_by = User.where(staff: true).find(initiated_by_id)
    return unless begin_analysis(review)

    analysis_run = WeeklyExperiment::Analyzer.call(review:, initiated_by:)
    complete_analysis(review, analysis_run)
  rescue Ai::RateLimitError, Ai::TimeoutError, Ai::ConnectionError => error
    Rails.logger.warn(
      "[WeeklyExperimentAnalysisJob] account=#{account_id} review=#{weekly_review_id} retryable=#{error.class}"
    )
    raise
  rescue WeeklyExperiment::Analyzer::InvalidReview,
    WeeklyExperiment::TrustValidator::UntrustedResponse,
    Ai::ResponseParser::ParseError,
    JSON::Schema::ValidationError,
    Ai::Error => error
    fail_review(review, error)
  rescue => error
    fail_review(review, error) if defined?(review) && review
    Rails.logger.error(
      "[WeeklyExperimentAnalysisJob] account=#{account_id} review=#{weekly_review_id} " \
      "unexpected=#{error.class}: #{error.message}"
    )
    raise if Rails.env.local?
  end

  private

  def begin_analysis(review)
    review.with_lock do
      return false unless review.status_collecting? || review.status_analyzing? || review.status_failed?

      review.update!(status: :analyzing)
      true
    end
  end

  def complete_analysis(review, analysis_run)
    WeeklyReview.transaction do
      analysis_run.update!(status: :succeeded, completed_at: Time.current, error_message: nil)
      review.update!(status: :review_ready)
    end
    Rails.logger.info(
      "[WeeklyExperimentAnalysisJob] account=#{review.account_id} review=#{review.id} analysis=#{analysis_run.id} ready"
    )
  end

  def fail_review(review, error)
    review&.update!(status: :failed)
    Rails.logger.error(
      "[WeeklyExperimentAnalysisJob] account=#{review&.account_id} review=#{review&.id} " \
      "failed=#{error.class}: #{error.message.to_s.first(500)}"
    )
  end
end
