# frozen_string_literal: true

module Admin
  class WeeklyReviewRevisionsController < BaseController
    class RevisionError < StandardError; end

    ALLOWED_FIELDS = CandidateRevision::ALLOWED_FIELDS.freeze

    def create
      review = WeeklyReview.find(params[:weekly_review_id])
      review.with_lock do
        validate_transition!(review)
        review.create_candidate_revision!(
          revision_data: revision_data,
          revised_at: Time.current
        )
        review.update!(status: :qualified)
      end

      redirect_to admin_weekly_review_path(review),
        notice: "Revision recorded. Confirm the revised delivery separately."
    rescue RevisionError, ActiveRecord::RecordInvalid => error
      redirect_to admin_weekly_review_path(params[:weekly_review_id]), alert: error.message
    end

    private

    def validate_transition!(review)
      raise RevisionError, "a revision already exists" if review.candidate_revision
      raise RevisionError, "a terminal decision already exists" if review.terminal_decision
      unless review.recommendation_decisions.one? && review.recommendation_decisions.last.action_improve?
        raise RevisionError, "one Improve decision is required before revision"
      end

      unsupported_fields = params.require(:revision).keys - ALLOWED_FIELDS
      if unsupported_fields.any?
        raise RevisionError, "unsupported revision fields: #{unsupported_fields.join(', ')}"
      end
    end

    def revision_data
      params.require(:revision).permit(*ALLOWED_FIELDS).to_h.stringify_keys
    end
  end
end
