# frozen_string_literal: true

class WeeklyExperiment::ExperimentBriefBuilder
  class BriefError < StandardError; end

  def self.call(review:)
    new(review:).call
  end

  def initialize(review:)
    @review = review
  end

  def call
    return review.experiment_brief if review.experiment_brief

    candidate = review.effective_candidate
    raise BriefError, "an experiment candidate is required" unless candidate

    review.create_experiment_brief!(content: markdown(candidate))
  end

  private

  attr_reader :review

  def markdown(candidate)
    <<~MARKDOWN
      # #{candidate.title}

      - **Account:** #{review.account.name}
      - **Week of:** #{review.week_of.iso8601}
      - **Lifecycle stage:** #{candidate.lifecycle_stage}
      - **Confidence:** #{candidate.confidence}

      ## Experiment

      - **Hypothesis:** #{candidate.hypothesis}
      - **Audience:** #{candidate.audience}
      - **Trigger:** #{candidate.trigger}
      - **Bounded change:** #{candidate.bounded_change}
      - **Exclusions:** #{candidate.exclusions.to_sentence}
      - **Primary metric:** #{candidate.primary_metric}
      - **Guardrails:** #{candidate.guardrails.to_sentence}
      - **Duration or sample rule:** #{candidate.duration_or_sample_rule}
      - **Kill condition:** #{candidate.kill_condition}
      - **Expected effect:** #{candidate.expected_effect}

      ## Evidence and reasoning

      **Observed fact:** #{candidate.observed}

      **Inference:** #{candidate.inference}

      **Alternative explanation:** #{candidate.alternative_explanation}

      ## Citations

      #{citations}
    MARKDOWN
  end

  def citations
    review.selected_candidate.evidence_items.includes(:competitor_program).order(:captured_at).map do |evidence|
      links = [ "[source](#{evidence.source_url})" ]
      links << "[comparison](#{evidence.comparison_url})" if evidence.comparison_url.present?
      "- #{evidence.captured_at.iso8601} — #{evidence.competitor_program.name} — #{links.join(' — ')}"
    end.join("\n")
  end
end
