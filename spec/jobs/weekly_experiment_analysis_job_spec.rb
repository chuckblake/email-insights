require "rails_helper"

RSpec.describe WeeklyExperimentAnalysisJob, type: :job do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences

  let(:account) { accounts(:default_account) }
  let(:review) { weekly_reviews(:collecting) }
  let(:admin) { users(:admin_user) }

  it "marks a successful analysis ready for human review" do
    run = review.analysis_runs.create!(
      initiated_by: admin,
      status: :running,
      model: "claude-sonnet-4-5",
      response_payload: {},
      started_at: Time.current
    )
    allow(WeeklyExperiment::Analyzer).to receive(:call).and_return(run)

    described_class.perform_now(account.id, review.id, admin.id)

    expect(run.reload).to be_status_succeeded
    expect(run.completed_at).to be_present
    expect(review.reload).to be_status_review_ready
  end

  it "marks a permanent validation failure on the review" do
    allow(WeeklyExperiment::Analyzer).to receive(:call)
      .and_raise(WeeklyExperiment::TrustValidator::UntrustedResponse, "unknown evidence")

    expect {
      described_class.perform_now(account.id, review.id, admin.id)
    }.not_to raise_error

    expect(review.reload).to be_status_failed
  end

  it "marks and re-raises unexpected errors in test" do
    allow(WeeklyExperiment::Analyzer).to receive(:call).and_raise(StandardError, "unexpected")

    expect {
      described_class.perform_now(account.id, review.id, admin.id)
    }.to raise_error(StandardError, "unexpected")

    expect(review.reload).to be_status_failed
  end

  it "re-finds the review through its account" do
    expect {
      described_class.perform_now(accounts(:other_account).id, review.id, admin.id)
    }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "is idempotent after a review is ready" do
    ready = weekly_reviews(:ready)
    expect(WeeklyExperiment::Analyzer).not_to receive(:call)

    described_class.perform_now(ready.account_id, ready.id, admin.id)
  end

  it "enqueues record IDs rather than serialized records" do
    expect {
      described_class.perform_later(account.id, review.id, admin.id)
    }.to have_enqueued_job(described_class).with(account.id, review.id, admin.id)
  end

  it "declares retry handlers for transient AI errors" do
    handled_errors = described_class.rescue_handlers.map(&:first)

    expect(handled_errors).to include(
      "Ai::RateLimitError",
      "Ai::TimeoutError",
      "Ai::ConnectionError"
    )
  end
end
