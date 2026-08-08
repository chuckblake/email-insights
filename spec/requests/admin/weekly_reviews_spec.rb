require "rails_helper"

RSpec.describe "Admin weekly reviews", type: :request do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences

  let(:admin) { users(:admin_user) }
  let(:profile) { pilot_profiles(:default_profile) }

  context "as an admin" do
    before { sign_in_as(admin) }

    it "creates a review with an explicit account-scoped evidence snapshot" do
      evidence_ids = [ evidence_items(:welcome_change).id, evidence_items(:post_purchase_change).id ]

      expect {
        post admin_pilot_profile_weekly_reviews_path(profile), params: {
          weekly_review: { week_of: "2026-08-24", evidence_item_ids: evidence_ids }
        }
      }.to change(profile.account.weekly_reviews, :count).by(1)
        .and change(WeeklyReviewEvidence, :count).by(2)

      review = profile.account.weekly_reviews.order(:created_at).last
      expect(response).to redirect_to(admin_weekly_review_path(review))
      expect(review.evidence_item_ids.sort).to eq(evidence_ids.sort)
    end

    it "rejects evidence from another account" do
      expect {
        post admin_pilot_profile_weekly_reviews_path(profile), params: {
          weekly_review: {
            week_of: "2026-08-24",
            evidence_item_ids: [ evidence_items(:other_evidence).id ]
          }
        }
      }.not_to change(WeeklyReview, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "enqueues analysis only once while a review is already analyzing" do
      review = weekly_reviews(:collecting)

      expect {
        post analyze_admin_weekly_review_path(review)
      }.to have_enqueued_job(WeeklyExperimentAnalysisJob)
        .with(review.account_id, review.id, admin.id)

      expect {
        post analyze_admin_weekly_review_path(review)
      }.not_to have_enqueued_job(WeeklyExperimentAnalysisJob)
    end

    it "qualifies the deterministic winner without delivering it" do
      review = weekly_reviews(:ready)
      review.update!(selected_candidate: nil, outcome_kind: nil, selection_reason: nil, prepared_at: nil)

      expect {
        post qualify_admin_weekly_review_path(review)
      }.not_to have_enqueued_mail

      expect(response).to redirect_to(admin_weekly_review_path(review))
      expect(review.reload).to be_status_qualified
      expect(review).to be_outcome_kind_experiment
      expect(review.selected_candidate).to eq(experiment_candidates(:qualifying))
      expect(review.reply_code).to be_present
      expect(review.prepared_at).to be_present
    end

    it "qualifies an explicit quiet week when no candidate clears the threshold" do
      review = weekly_reviews(:collecting)
      review.update!(status: :review_ready)

      post qualify_admin_weekly_review_path(review)

      expect(review.reload).to be_status_qualified
      expect(review).to be_outcome_kind_no_recommendation
      expect(review.selected_candidate).to be_nil
      expect(review.selection_reason).to include("No candidate cleared")
    end

    it "rejects qualification while analysis is running" do
      review = weekly_reviews(:collecting)
      review.update!(status: :analyzing)

      post qualify_admin_weekly_review_path(review)

      expect(response).to have_http_status(:unprocessable_content)
      expect(review.reload).to be_status_analyzing
    end

    it "returns an already-qualified outcome idempotently" do
      review = weekly_reviews(:ready)
      review.update!(status: :qualified)
      original_attributes = review.attributes.slice(
        "selected_candidate_id", "outcome_kind", "reply_code", "prepared_at"
      )

      post qualify_admin_weekly_review_path(review)

      expect(response).to redirect_to(admin_weekly_review_path(review))
      expect(review.reload.attributes.slice(*original_attributes.keys)).to eq(original_attributes)
    end

    it "renders the review screen with evidence, costs, candidates, and no delivery action" do
      get admin_weekly_review_path(weekly_reviews(:ready))

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alpha added a second educational message")
      expect(response.body).to include("Teach before the second offer")
      expect(response.body).to include("AI cost")
      expect(response.body).not_to include("Send recommendation")
    end

    it "requires a separate confirmed action to enqueue delivery" do
      review = weekly_reviews(:ready)
      review.recommendation_deliveries.destroy_all
      review.candidate_revision&.destroy!
      review.update!(status: :qualified)

      expect {
        post deliver_admin_weekly_review_path(review)
      }.to have_enqueued_mail(MondayExperimentMailer, :weekly_review)

      expect(response).to redirect_to(admin_weekly_review_path(review))
      expect(review.reload).to be_status_delivery_enqueued
    end

    it "names the exact recipient in the delivery confirmation" do
      review = weekly_reviews(:ready)
      review.update!(status: :qualified)

      get admin_weekly_review_path(review)

      expect(response.body).to include("Send this recommendation to lifecycle@example.com?")
    end

    it "renders the internal pilot scorecard" do
      get pilot_report_admin_weekly_reviews_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Pilot verdict")
      expect(response.body).to include("Contract target")
    end
  end

  context "as a regular user" do
    it "denies access" do
      sign_in_as(users(:regular_user))

      get admin_weekly_reviews_path

      expect(response).to redirect_to(root_path)
    end
  end
end
