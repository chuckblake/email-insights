require "rails_helper"

RSpec.describe WeeklyExperiment::Deliverer do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_deliveries, :recommendation_decisions,
    :candidate_revisions

  let(:review) { weekly_reviews(:ready) }
  let(:admin) { users(:admin_user) }

  context "before the initial delivery" do
    before do
      review.recommendation_deliveries.destroy_all
      review.candidate_revision&.destroy!
      review.update!(status: :qualified)
    end

    it "records and enqueues the initial delivery exactly once" do
      freeze_time do
        expect {
          @delivery = described_class.call(review: review, delivered_by: admin)
        }.to change(review.recommendation_deliveries, :count).by(1)
          .and have_enqueued_mail(MondayExperimentMailer, :weekly_review)

        expect(@delivery.sequence).to eq(1)
        expect(@delivery.recipient).to eq(pilot_profiles(:default_profile).lifecycle_lead_email)
        expect(@delivery.enqueued_at).to eq(Time.current)
        expect(@delivery.enqueued_by).to eq(admin)
        expect(review.reload).to be_status_delivery_enqueued
      end
    end

    it "returns the existing same-sequence delivery without enqueueing again" do
      first_delivery = described_class.call(review: review, delivered_by: admin)

      expect {
        expect(described_class.call(review: review, delivered_by: admin)).to eq(first_delivery)
      }.not_to have_enqueued_mail(MondayExperimentMailer, :weekly_review)

      expect(review.recommendation_deliveries.count).to eq(1)
    end

    it "rejects delivery before qualification" do
      review.update!(status: :review_ready)

      expect {
        described_class.call(review: review, delivered_by: admin)
      }.to raise_error(described_class::DeliveryError, /qualified/)
    end

    it "rejects delivery without an active pilot profile" do
      pilot_profiles(:default_profile).update!(status: :withdrawn)

      expect {
        described_class.call(review: review, delivered_by: admin)
      }.to raise_error(described_class::DeliveryError, /active pilot profile/)
    end
  end

  it "allows one explicitly revised second delivery" do
    recommendation_deliveries(:revised_delivery).destroy!
    review.update!(status: :delivery_enqueued)

    expect {
      delivery = described_class.call(review: review, delivered_by: admin)
      expect(delivery.sequence).to eq(2)
    }.to change(review.recommendation_deliveries, :count).by(1)
      .and have_enqueued_mail(MondayExperimentMailer, :weekly_review)
  end
end
