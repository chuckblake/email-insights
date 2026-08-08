require "rails_helper"

RSpec.describe WeeklyExperiment::PilotReport do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_decisions, :candidate_revisions,
    :experiment_briefs

  let(:pilot_reviews) do
    %i[
      pilot_alpha_week_one pilot_alpha_week_two
      pilot_beta_week_one pilot_beta_week_two
      pilot_gamma_week_one pilot_gamma_week_two
      pilot_delta_week_one pilot_delta_week_two
      pilot_epsilon_week_one pilot_epsilon_week_two
    ].map { |name| weekly_reviews(name) }
  end
  let(:scope) { WeeklyReview.where(id: pilot_reviews.map(&:id)) }

  it "proceeds only when every product-contract gate passes" do
    result = described_class.call(scope: scope)

    expect(result.verdict).to eq(:proceed)
    expect(result.metrics.fetch(:teams)).to eq(5)
    expect(result.metrics.fetch(:customer_weeks)).to eq(10)
    expect(result.metrics.fetch(:terminal_approvals)).to eq(10)
    expect(result.reasons).to be_empty
  end

  it "stops when fewer than three customer-weeks reach terminal approval" do
    pilot_reviews.drop(2).each do |review|
      decision = review.recommendation_decisions.last
      decision.update!(action: :pass, pass_reason: :no_capacity, judged_new_or_reframed: false)
      review.experiment_brief&.destroy!
    end

    result = described_class.call(scope: scope)

    expect(result.verdict).to eq(:stop)
    expect(result.reasons).to include(
      "Fewer than 3 of 10 customer-weeks reached approval after the improvement opportunity."
    )
  end

  it "stops when no approved planning artifacts exist" do
    scope.includes(:experiment_brief).each { |review| review.experiment_brief&.destroy! }

    result = described_class.call(scope: scope)

    expect(result.verdict).to eq(:stop)
    expect(result.reasons).to include("No approved experiment briefs were created.")
  end

  it "stops when no team takes a concrete budget action" do
    PilotProfile.where(account_id: scope.select(:account_id)).update_all(paid_or_budgeted: false)

    result = described_class.call(scope: scope)

    expect(result.verdict).to eq(:stop)
    expect(result.reasons).to include("No pilot team paid or set aside budget.")
  end

  it "reframes a complete pilot that misses a non-terminal usability gate" do
    pilot_reviews.first.recommendation_decisions.last.update!(review_seconds: 601)

    result = described_class.call(scope: scope)

    expect(result.verdict).to eq(:reframe)
    expect(result.reasons).to include("Maximum review time exceeded 10 minutes.")
  end

  it "keeps quiet weeks in the customer-week denominator" do
    quiet_review = pilot_reviews.first
    quiet_review.recommendation_decisions.destroy_all
    quiet_review.experiment_brief&.destroy!
    quiet_review.update!(outcome_kind: :no_recommendation)

    result = described_class.call(scope: scope)

    expect(result.metrics.fetch(:customer_weeks)).to eq(10)
    expect(result.metrics.fetch(:terminal_approvals)).to eq(9)
  end
end
