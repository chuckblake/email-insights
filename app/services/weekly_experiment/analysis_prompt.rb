# frozen_string_literal: true

class WeeklyExperiment::AnalysisPrompt
  include Ai::Promptable

  SYSTEM_PROMPT = <<~PROMPT.squish.freeze
    You are an evidence-grounded lifecycle experiment analyst. Return only JSON matching the supplied contract.
    Distinguish observation from inference, cite only supplied evidence IDs, give a plausible alternative explanation,
    and propose one bounded customer test. Never infer competitor opens, clicks, revenue, conversions, causal lift,
    audience size, or business performance. Prefer durable lifecycle learning over creative imitation. Return an empty
    candidates array when the evidence does not support a useful test.
  PROMPT

  model "claude-sonnet-4-5"
  temperature 0.2
  purpose "weekly_experiment_analysis"

  def initialize(review:, initiated_by:)
    @review = review
    self.account = review.account
    self.user = initiated_by
  end

  def system_prompt = SYSTEM_PROMPT

  def content
    Ai::Prompt.render(
      "weekly_experiment/analyze",
      profile: profile_payload,
      evidence: evidence_payload
    )
  end

  private

  attr_reader :review

  def profile_payload
    profile = review.account.pilot_profile
    {
      account: review.account.name,
      week_of: review.week_of.iso8601,
      lifecycle_flows: profile.lifecycle_flows,
      priorities: profile.priorities,
      constraints: profile.constraints,
      preferred_metrics: profile.preferred_metrics
    }
  end

  def evidence_payload
    review.evidence_items.includes(:competitor_program).order(:id).map do |item|
      {
        id: item.id,
        competitor_program: item.competitor_program.name,
        captured_at: item.captured_at.iso8601,
        observation: item.observation,
        source_url: item.source_url,
        comparison_url: item.comparison_url,
        collection_method: item.collection_method
      }
    end
  end
end
