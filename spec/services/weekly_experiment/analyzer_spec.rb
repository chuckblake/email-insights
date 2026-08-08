require "rails_helper"

RSpec.describe WeeklyExperiment::Analyzer do
  include WeeklyExperimentPayloads

  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences

  let(:review) { weekly_reviews(:collecting) }
  let(:admin) { users(:admin_user) }
  let(:client) { instance_double(Ai::Clients::RubyLLM) }
  let(:payload) { valid_weekly_experiment_payload(review) }

  before do
    allow(Ai::Client).to receive(:from_prompt).and_return(client)
  end

  it "persists candidates and evidence joins in one analysis run" do
    allow(client).to receive(:ask).and_return(payload.to_json)

    expect {
      @run = described_class.call(review: review, initiated_by: admin)
    }.to change(review.experiment_candidates, :count).by(2)
      .and change(CandidateEvidence, :count).by(2)

    expect(@run).to be_status_running
    expect(@run.response_payload).to eq(payload)
    expect(@run.experiment_candidates.order(:position).map(&:title)).to eq(
      [ "Teach before the first offer", "Move education ahead of replenishment" ]
    )
  end

  it "attributes the prompt and includes only customer context and snapshotted evidence" do
    allow(client).to receive(:ask).and_return(payload.to_json)

    expect(Ai::Client).to receive(:from_prompt) do |prompt|
      expect(prompt.account).to eq(review.account)
      expect(prompt.user).to eq(admin)
      expect(prompt.purpose).to eq("weekly_experiment_analysis")
      expect(prompt.content).to include(review.account.name)
      expect(prompt.content).to include(evidence_items(:welcome_change).observation)
      expect(prompt.content).not_to include(evidence_items(:other_evidence).observation)
      client
    end

    described_class.call(review: review, initiated_by: admin)
  end

  it "rejects missing customer context without dispatching" do
    pilot_profiles(:default_profile).update_column(:data, {
      lifecycle_flows: [], priorities: [], constraints: [], preferred_metrics: []
    })

    expect(Ai::Client).not_to receive(:from_prompt)
    expect {
      described_class.call(review: review, initiated_by: admin)
    }.to raise_error(described_class::InvalidReview, /customer context/)
  end

  it "rejects an empty evidence snapshot without dispatching" do
    review.weekly_review_evidences.destroy_all

    expect(Ai::Client).not_to receive(:from_prompt)
    expect {
      described_class.call(review: review, initiated_by: admin)
    }.to raise_error(described_class::InvalidReview, /evidence snapshot/)
  end

  it "marks the run failed for malformed JSON without partial candidates" do
    allow(client).to receive(:ask).and_return("not JSON")
    candidate_count = review.experiment_candidates.count

    expect {
      described_class.call(review: review, initiated_by: admin)
    }.to raise_error(Ai::ResponseParser::ParseError)

    expect(review.experiment_candidates.count).to eq(candidate_count)
    expect(review.analysis_runs.order(:created_at).last).to be_status_failed
  end

  it "rejects schema-invalid responses without partial candidates" do
    payload["candidates"][0].delete("title")
    allow(client).to receive(:ask).and_return(payload.to_json)
    candidate_count = review.experiment_candidates.count

    expect {
      described_class.call(review: review, initiated_by: admin)
    }.to raise_error(JSON::Schema::ValidationError)

    expect(review.experiment_candidates.count).to eq(candidate_count)
  end

  it "records provider failure on the analysis run" do
    allow(client).to receive(:ask).and_raise(Ai::TimeoutError, "provider timed out")

    expect {
      described_class.call(review: review, initiated_by: admin)
    }.to raise_error(Ai::TimeoutError, /provider timed out/)

    run = review.analysis_runs.order(:created_at).last
    expect(run).to be_status_failed
    expect(run.error_message).to eq("provider timed out")
  end
end
