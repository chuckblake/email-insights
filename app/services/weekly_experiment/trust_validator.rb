# frozen_string_literal: true

class WeeklyExperiment::TrustValidator
  class UntrustedResponse < StandardError; end

  REQUIRED_GROUNDING_FIELDS = %w[observed inference alternative_explanation].freeze
  UNSUPPORTED_PERFORMANCE = /\b(open rate|click rate|ctr|revenue|conversion rate|causal lift|performance lift)\b/i

  def self.call!(review:, payload:)
    new(review:, payload:).call!
  end

  def initialize(review:, payload:)
    @review = review
    @payload = payload.deep_stringify_keys
  end

  def call!
    candidates.each_with_index { |candidate, index| validate_candidate!(candidate, index) }
    true
  end

  private

  attr_reader :review, :payload

  def candidates
    payload.fetch("candidates")
  end

  def validate_candidate!(candidate, index)
    validate_evidence_ids!(candidate, index)
    validate_lifecycle_stage!(candidate, index)
    validate_grounding_fields!(candidate, index)
    validate_observed_claims!(candidate, index)
  end

  def validate_evidence_ids!(candidate, index)
    unknown_ids = candidate.fetch("evidence_item_ids") - review.evidence_item_ids
    return if unknown_ids.empty?

    raise UntrustedResponse, "candidate #{index + 1} cites unknown evidence IDs: #{unknown_ids.join(', ')}"
  end

  def validate_lifecycle_stage!(candidate, index)
    lifecycle_flows = review.account.pilot_profile.lifecycle_flows
    return if lifecycle_flows.include?(candidate.fetch("lifecycle_stage"))

    raise UntrustedResponse, "candidate #{index + 1} uses an unknown lifecycle stage"
  end

  def validate_grounding_fields!(candidate, index)
    blank_field = REQUIRED_GROUNDING_FIELDS.find { |field| candidate[field].blank? }
    return unless blank_field

    raise UntrustedResponse, "candidate #{index + 1} has a blank #{blank_field}"
  end

  def validate_observed_claims!(candidate, index)
    return unless candidate.fetch("observed").match?(UNSUPPORTED_PERFORMANCE)

    raise UntrustedResponse, "candidate #{index + 1} contains unsupported competitor performance language"
  end
end
