require "rails_helper"

RSpec.describe WeeklyExperiment::ExperimentBriefBuilder do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :candidate_revisions, :experiment_briefs

  let(:review) { weekly_reviews(:ready) }

  before do
    review.experiment_brief&.destroy!
    review.association(:experiment_brief).reset
  end

  it "builds a complete Markdown handoff from the effective candidate and original evidence" do
    queued_jobs = ActiveJob::Base.queue_adapter.enqueued_jobs.size
    expect {
      @brief = described_class.call(review: review)
    }.to change(ExperimentBrief, :count).by(1)

    expect(ActiveJob::Base.queue_adapter.enqueued_jobs.size).to eq(queued_jobs)
    content = @brief.content
    candidate = review.selected_candidate
    expect(content).to include("# #{candidate.title}")
    expect(content).to include(review.account.name)
    expect(content).to include(review.week_of.iso8601)
    expect(content).to include("Repeat purchasers")
    expect(content).to include(candidate.observed)
    expect(content).to include(candidate.inference)
    expect(content).to include(candidate.alternative_explanation)
    expect(content).to include(evidence_items(:welcome_change).source_url)
    expect(content).to include(evidence_items(:welcome_change).comparison_url)
  end

  it "is idempotent" do
    first_brief = described_class.call(review: review)

    expect {
      expect(described_class.call(review: review)).to eq(first_brief)
    }.not_to change(ExperimentBrief, :count)
  end
end
