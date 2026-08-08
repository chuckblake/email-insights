require "rails_helper"

RSpec.describe WeeklyExperiment::CandidateSelector do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences

  let(:review) { weekly_reviews(:ready) }

  it "selects the highest-scoring eligible candidate" do
    expect(described_class.call(review: review)).to eq(experiment_candidates(:qualifying))
  end

  it "returns nil when no candidate clears every threshold" do
    experiment_candidates(:qualifying).update!(relevance_score: 0)

    expect(described_class.call(review: review)).to be_nil
  end

  it "returns nil when the total score is below five" do
    experiment_candidates(:qualifying).update!(evidence_score: 1, novelty_score: 1, relevance_score: 1)

    expect(described_class.call(review: review)).to be_nil
  end

  it "prefers durable learning when scores tie" do
    reusable = experiment_candidates(:qualifying)
    imitation = experiment_candidates(:weak)
    imitation.update!(evidence_score: 2, novelty_score: 2, relevance_score: 1)

    expect(described_class.call(review: review)).to eq(reusable)
  end

  it "uses evidence, relevance, and ID as deterministic tie breakers" do
    qualifying = experiment_candidates(:qualifying)
    weak = experiment_candidates(:weak)
    qualifying.update!(durable_learning: false, evidence_score: 2, novelty_score: 1, relevance_score: 2)
    weak.update!(durable_learning: false, evidence_score: 1, novelty_score: 2, relevance_score: 2)

    expect(described_class.call(review: review)).to eq(qualifying)
  end
end
