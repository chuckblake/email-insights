# frozen_string_literal: true

class WeeklyExperiment::Analyzer
  class InvalidReview < StandardError; end

  CANDIDATE_ATTRIBUTES = %w[
    title lifecycle_stage observed inference alternative_explanation confidence
    customer_relevance hypothesis audience trigger bounded_change exclusions
    primary_metric guardrails duration_or_sample_rule kill_condition expected_effect
    evidence_score novelty_score relevance_score durable_learning
  ].freeze

  def self.call(review:, initiated_by:)
    new(review:, initiated_by:).call
  end

  def initialize(review:, initiated_by:)
    @review = review
    @initiated_by = initiated_by
  end

  def call
    validate_review!
    @analysis_run = review.analysis_runs.create!(
      initiated_by: initiated_by,
      status: :running,
      model: WeeklyExperiment::AnalysisPrompt.model,
      response_payload: {},
      started_at: Time.current
    )

    response = Ai::Client.from_prompt(prompt).ask
    payload = parse(response)
    validate_schema!(payload)
    WeeklyExperiment::TrustValidator.call!(review:, payload:)
    persist_candidates!(payload)

    analysis_run
  rescue => error
    mark_run_failed(error)
    raise
  end

  private

  attr_reader :review, :initiated_by, :analysis_run

  def validate_review!
    profile = review.account.pilot_profile
    unless profile&.ready_for_analysis?
      raise InvalidReview, "complete customer context and a 5–10 program watchlist are required"
    end
    raise InvalidReview, "the weekly evidence snapshot cannot be empty" if review.evidence_items.empty?
    raise InvalidReview, "the analysis initiator must be a staff user" unless initiated_by&.staff?
  end

  def prompt
    @prompt ||= WeeklyExperiment::AnalysisPrompt.new(review:, initiated_by:)
  end

  def parse(response)
    Ai::ResponseParser.new(required_keys: [:candidates], strict: true)
      .parse!(response)
      .except(:response_format)
      .deep_stringify_keys
  end

  def validate_schema!(payload)
    JSON::Validator.validate!(schema, payload)
  end

  def schema
    @schema ||= JSON.parse(Rails.root.join("config/schemas/weekly_experiment_analysis.json").read)
  end

  def persist_candidates!(payload)
    AnalysisRun.transaction do
      analysis_run.update!(response_payload: payload)
      review.experiment_candidates.destroy_all
      payload.fetch("candidates").each_with_index do |attributes, index|
        candidate = analysis_run.experiment_candidates.create!(
          attributes.slice(*CANDIDATE_ATTRIBUTES).merge(
            "weekly_review" => review,
            "position" => index + 1
          )
        )
        attributes.fetch("evidence_item_ids").each do |evidence_item_id|
          candidate.candidate_evidences.create!(evidence_item_id:)
        end
      end
    end
  end

  def mark_run_failed(error)
    return unless analysis_run&.persisted?

    analysis_run.update_columns(
      status: AnalysisRun.statuses.fetch("failed"),
      error_message: error.message.to_s.first(500),
      completed_at: Time.current,
      updated_at: Time.current
    )
  end
end
