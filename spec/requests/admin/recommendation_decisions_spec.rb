require "rails_helper"

RSpec.describe "Admin recommendation decisions", type: :request do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_deliveries, :recommendation_decisions,
    :candidate_revisions, :experiment_briefs, :test_outcomes

  let(:admin) { users(:admin_user) }
  let(:review) { weekly_reviews(:ready) }

  before do
    sign_in_as(admin)
    review.recommendation_decisions.destroy_all
    review.candidate_revision&.destroy!
    review.experiment_brief&.destroy!
    review.test_outcome&.destroy!
    review.reload.update!(status: :delivery_enqueued)
  end

  it "accepts an initial Approve and creates one experiment brief" do
    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: {
          action: "approve", review_seconds: 120, judged_new_or_reframed: "1"
        }
      }
    }.to change(review.recommendation_decisions, :count).by(1)
      .and change(ExperimentBrief, :count).by(1)

    expect(response).to redirect_to(admin_weekly_review_path(review))
    expect(review.reload).to be_status_decided
    expect(review.terminal_decision).to be_action_approve
  end

  it "accepts Improve with feedback and keeps the decision open" do
    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: {
        action: "improve",
        feedback: "Use repeat purchasers.",
        review_seconds: 180,
        judged_new_or_reframed: "1"
      }
    }

    expect(review.reload).to be_decision_open
    expect(review.recommendation_decisions.last.sequence).to eq(1)
    expect(review.recommendation_decisions.last).to be_action_improve
    expect(review).to be_status_delivery_enqueued
  end

  it "rejects Improve without feedback and positive review time" do
    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: { action: "improve", feedback: "", review_seconds: 0 }
      }
    }.not_to change(RecommendationDecision, :count)
  end

  it "accepts Pass only with a structured reason" do
    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: {
          action: "pass", pass_reason: "no_capacity", review_seconds: 90
        }
      }
    }.to change(review.recommendation_decisions, :count).by(1)

    expect(review.reload).to be_status_decided
    expect(review.terminal_decision).to be_pass_reason_no_capacity
  end

  it "rejects Pass without a structured reason" do
    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: { action: "pass", review_seconds: 90 }
      }
    }.not_to change(RecommendationDecision, :count)
  end

  it "allows only one Improve before a terminal decision" do
    submit_improve

    expect {
      submit_improve
    }.not_to change(RecommendationDecision, :count)
  end

  it "accepts Approve after one constrained revision" do
    submit_improve
    post admin_weekly_review_revision_path(review), params: {
      revision: { audience: "Repeat purchasers" }
    }
    review.reload.update!(status: :delivery_enqueued)

    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: { action: "approve", review_seconds: 60 }
    }

    expect(review.reload).to be_status_decided
    expect(review.terminal_decision.sequence).to eq(2)
    expect(review.terminal_decision).to be_action_approve
  end

  it "rejects decisions after Approve or Pass" do
    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: { action: "approve", review_seconds: 60 }
    }

    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: { action: "pass", pass_reason: "irrelevant", review_seconds: 30 }
      }
    }.not_to change(RecommendationDecision, :count)
  end

  it "rejects card decisions for a no-recommendation review" do
    quiet = weekly_reviews(:quiet)
    quiet.update!(status: :delivery_enqueued)

    expect {
      post admin_weekly_review_recommendation_decisions_path(quiet), params: {
        recommendation_decision: { action: "approve", review_seconds: 30 }
      }
    }.not_to change(RecommendationDecision, :count)
  end

  it "allows only revision fields and never mutates the original candidate or evidence" do
    submit_improve
    candidate = review.selected_candidate
    original_attributes = candidate.attributes.slice("audience", "observed", "primary_metric")
    original_evidence_ids = candidate.evidence_item_ids

    expect {
      post admin_weekly_review_revision_path(review), params: {
        revision: { audience: "Repeat purchasers", observed: "Changed observation" }
      }
    }.not_to change(CandidateRevision, :count)

    post admin_weekly_review_revision_path(review), params: {
      revision: { audience: "Repeat purchasers", primary_metric: "Repeat purchase rate" }
    }

    expect(review.reload.effective_candidate.audience).to eq("Repeat purchasers")
    expect(candidate.reload.attributes.slice(*original_attributes.keys)).to eq(original_attributes)
    expect(candidate.evidence_item_ids).to eq(original_evidence_ids)
    expect(review).to be_status_qualified
  end

  it "rejects a second revision" do
    submit_improve
    post admin_weekly_review_revision_path(review), params: {
      revision: { audience: "Repeat purchasers" }
    }

    expect {
      post admin_weekly_review_revision_path(review), params: {
        revision: { hypothesis: "Try another hypothesis" }
      }
    }.not_to change(CandidateRevision, :count)
  end

  it "stores a customer-provided outcome verbatim after approval" do
    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: { action: "approve", review_seconds: 60 }
    }

    post record_outcome_admin_weekly_review_path(review), params: {
      test_outcome: { result: "Customer says +3.2%", notes: "Raw customer report; not verified." }
    }

    expect(response).to redirect_to(admin_weekly_review_path(review))
    expect(review.reload.test_outcome.result).to eq("Customer says +3.2%")
    expect(review.test_outcome.notes).to eq("Raw customer report; not verified.")
    expect(review.test_outcome.recorded_at).to be_present
  end

  it "downloads the approved Markdown experiment brief" do
    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: { action: "approve", review_seconds: 60 }
    }

    get experiment_brief_admin_weekly_review_path(review)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/markdown")
    expect(response.headers["Content-Disposition"]).to include(
      "test-company-2026-08-17-experiment.md"
    )
    expect(response.body).to include(review.selected_candidate.observed)
  end

  it "denies non-admin decision capture" do
    sign_out
    sign_in_as(users(:regular_user))

    expect {
      post admin_weekly_review_recommendation_decisions_path(review), params: {
        recommendation_decision: { action: "approve", review_seconds: 60 }
      }
    }.not_to change(RecommendationDecision, :count)

    expect(response).to redirect_to(root_path)
  end

  def submit_improve
    post admin_weekly_review_recommendation_decisions_path(review), params: {
      recommendation_decision: {
        action: "improve",
        feedback: "Use repeat purchasers.",
        review_seconds: 180
      }
    }
  end
end
