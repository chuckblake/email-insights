# frozen_string_literal: true

class WeeklyExperiment::CandidateSelector
  def self.call(review:)
    eligible = review.experiment_candidates.select do |candidate|
      scores = [ candidate.evidence_score, candidate.novelty_score, candidate.relevance_score ]
      scores.all? { |score| score >= 1 } && scores.sum >= 5
    end

    eligible.min_by do |candidate|
      [
        -candidate.total_score,
        -(candidate.durable_learning? ? 1 : 0),
        -candidate.evidence_score,
        -candidate.relevance_score,
        candidate.id
      ]
    end
  end
end
