# frozen_string_literal: true

class MondayExperimentMailer < ApplicationMailer
  def weekly_review
    @delivery = params.fetch(:recommendation_delivery)
    @review = @delivery.weekly_review
    @candidate = candidate_for_delivery
    @evidence_items = (@candidate&.evidence_items || @review.evidence_items)
      .includes(:competitor_program)
      .order(:captured_at)
    @reply_url = reply_url

    mail(
      to: @delivery.recipient,
      subject: subject_line
    )
  end

  private

  def candidate_for_delivery
    return unless @review.outcome_kind_experiment?

    @delivery.sequence == 1 ? @review.selected_candidate : @review.effective_candidate
  end

  def subject_line
    if @review.outcome_kind_experiment?
      "Monday Experiment — Week of #{@review.week_of.iso8601}"
    else
      "Email Insights quiet week — Week of #{@review.week_of.iso8601}"
    end
  end

  def reply_url
    subject = "#{@review.reply_code} — APPROVE, IMPROVE, or PASS"
    body = "Decision: \n\nContext (optional): \n\nReference: #{@review.reply_code}"
    "mailto:support@emailinsights.com?subject=#{ERB::Util.url_encode(subject)}&body=#{ERB::Util.url_encode(body)}"
  end
end
