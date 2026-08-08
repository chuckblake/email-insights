# frozen_string_literal: true

module Admin
  class RecommendationDecisionsController < BaseController
    class DecisionError < StandardError; end

    def create
      review = WeeklyReview.find(params[:weekly_review_id])
      review.with_lock do
        validate_transition!(review)
        decision = review.recommendation_decisions.create!(
          decision_params.merge(
            sequence: review.recommendation_decisions.count + 1,
            decided_at: Time.current
          )
        )
        apply_decision!(review, decision)
      end

      redirect_to admin_weekly_review_path(review), notice: "Decision recorded."
    rescue DecisionError, ActiveRecord::RecordInvalid, ArgumentError => error
      redirect_to admin_weekly_review_path(params[:weekly_review_id]), alert: error.message
    end

    private

    def decision_params
      params.require(:recommendation_decision).permit(
        :action,
        :feedback,
        :pass_reason,
        :review_seconds,
        :judged_new_or_reframed
      )
    end

    def validate_transition!(review)
      raise DecisionError, "card decisions require an experiment outcome" unless review.outcome_kind_experiment?
      raise DecisionError, "the recommendation must be delivered before a decision" unless review.status_delivery_enqueued?
      raise DecisionError, "Approve and Pass are terminal" if review.terminal_decision

      decisions = review.recommendation_decisions.order(:sequence)
      raise DecisionError, "only two decisions are allowed" if decisions.size >= 2
      return if decisions.empty?

      raise DecisionError, "only Approve or Pass may follow Improve" unless decisions.last.action_improve?
      if params.dig(:recommendation_decision, :action) == "improve"
        raise DecisionError, "a second Improve is not allowed"
      end
      raise DecisionError, "record the constrained revision first" unless review.candidate_revision
    end

    def apply_decision!(review, decision)
      if decision.action_approve?
        WeeklyExperiment::ExperimentBriefBuilder.call(review:)
        review.update!(status: :decided)
      elsif decision.action_pass?
        review.update!(status: :decided)
      end
    end
  end
end
