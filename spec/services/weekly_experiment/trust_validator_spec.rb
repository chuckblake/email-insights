require "rails_helper"

RSpec.describe WeeklyExperiment::TrustValidator do
  include WeeklyExperimentPayloads

  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences

  let(:review) { weekly_reviews(:collecting) }
  let(:payload) { valid_weekly_experiment_payload(review) }

  it "accepts claims grounded in the weekly evidence snapshot" do
    expect(described_class.call!(review: review, payload: payload)).to be true
  end

  it "rejects a citation outside the review evidence snapshot" do
    payload["candidates"][0]["evidence_item_ids"] = [ 999_999 ]

    expect {
      described_class.call!(review: review, payload: payload)
    }.to raise_error(described_class::UntrustedResponse, /unknown evidence/)
  end

  it "rejects competitor performance language in observed facts" do
    payload["candidates"][0]["observed"] = "Conversion rate increased by 18%."

    expect {
      described_class.call!(review: review, payload: payload)
    }.to raise_error(described_class::UntrustedResponse, /unsupported competitor performance/)
  end

  it "rejects a lifecycle stage outside the customer context" do
    payload["candidates"][0]["lifecycle_stage"] = "Winback"

    expect {
      described_class.call!(review: review, payload: payload)
    }.to raise_error(described_class::UntrustedResponse, /unknown lifecycle stage/)
  end

  it "requires observation, inference, and an alternative explanation" do
    payload["candidates"][0]["alternative_explanation"] = ""

    expect {
      described_class.call!(review: review, payload: payload)
    }.to raise_error(described_class::UntrustedResponse, /alternative_explanation/)
  end

  it "does not reject owned metrics in the hypothesis or primary metric" do
    payload["candidates"][0]["hypothesis"] = "The change will increase conversion rate."
    payload["candidates"][0]["primary_metric"] = "Conversion rate"

    expect(described_class.call!(review: review, payload: payload)).to be true
  end
end
