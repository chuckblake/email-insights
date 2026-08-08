require "rails_helper"

RSpec.describe MondayExperimentMailer, type: :mailer do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items,
    :weekly_reviews, :weekly_review_evidences, :analysis_runs, :experiment_candidates,
    :candidate_evidences, :recommendation_deliveries, :candidate_revisions

  before { ActionMailer::Base.deliveries.clear }

  describe "#weekly_review for an experiment" do
    let(:delivery) { recommendation_deliveries(:initial_delivery) }
    let(:mail) { described_class.with(recommendation_delivery: delivery).weekly_review }
    let(:text) { mail.text_part.body.decoded }
    let(:html) { mail.html_part.body.decoded }

    it "uses the pilot recipient and generated application headers" do
      expect(mail.to).to eq([ delivery.recipient ])
      expect(mail.from).to eq([ "noreply@emailinsights.com" ])
      expect(mail.reply_to).to eq([ "support@emailinsights.com" ])
      expect(mail.subject).to eq("Monday Experiment — Week of 2026-08-17")
    end

    it "is multipart with complete HTML and canonical text" do
      expect(mail.parts.map(&:content_type)).to include(
        a_string_matching(/text\/html/),
        a_string_matching(/text\/plain/)
      )

      candidate = experiment_candidates(:qualifying)
      [
        candidate.lifecycle_stage,
        candidate.customer_relevance,
        candidate.observed,
        candidate.inference,
        candidate.alternative_explanation,
        candidate.confidence,
        candidate.hypothesis,
        candidate.audience,
        candidate.trigger,
        candidate.bounded_change,
        candidate.exclusions.first,
        candidate.primary_metric,
        candidate.guardrails.first,
        candidate.duration_or_sample_rule,
        candidate.kill_condition,
        candidate.expected_effect,
        evidence_items(:welcome_change).source_url,
        evidence_items(:welcome_change).comparison_url,
        delivery.weekly_review.reply_code,
        "APPROVE",
        "IMPROVE",
        "PASS"
      ].each { |content| expect(text).to include(content) }

      expect(html).to include("mailto:support@emailinsights.com")
      expect(html).not_to include("tracking")
    end

    it "renders the original candidate for the initial delivery" do
      expect(text).to include("New subscribers who have not purchased")
      expect(text).not_to include("Repeat purchasers")
    end

    it "renders the effective candidate for the explicitly revised delivery" do
      revised_mail = described_class.with(
        recommendation_delivery: recommendation_deliveries(:revised_delivery)
      ).weekly_review

      expect(revised_mail.text_part.body.decoded).to include("Repeat purchasers")
    end
  end

  describe "#weekly_review for a no-recommendation outcome" do
    let(:delivery) { recommendation_deliveries(:quiet_delivery) }
    let(:mail) { described_class.with(recommendation_delivery: delivery).weekly_review }
    let(:text) { mail.text_part.body.decoded }

    it "names the evidence window without inventing an experiment or decision CTA" do
      expect(mail.subject).to eq("Email Insights quiet week — Week of 2026-08-10")
      expect(text).to include("No candidate cleared the evidence, novelty, and relevance bar")
      expect(text).to include("Evidence window")
      expect(text).not_to include("THE MONDAY EXPERIMENT")
      expect(text).not_to include("APPROVE")
      expect(text).not_to include("IMPROVE")
      expect(text).not_to include("PASS")
    end
  end
end
