# frozen_string_literal: true

module Admin
  class WeeklyReviewsController < BaseController
    EXPERIMENT_SELECTION_REASON =
      "Highest-ranked candidate cleared evidence, novelty, and relevance thresholds."
    QUIET_WEEK_SELECTION_REASON =
      "No candidate cleared the evidence, novelty, and relevance threshold."

    before_action :set_pilot_profile, only: [:new, :create]
    before_action :set_weekly_review,
      only: [:show, :analyze, :qualify, :deliver, :experiment_brief, :record_outcome]

    def index
      @weekly_reviews = WeeklyReview.includes(:account, :selected_candidate).order(week_of: :desc)
    end

    def pilot_report
      scope = WeeklyReview.all
      scope = scope.where("week_of >= ?", params[:from]) if params[:from].present?
      scope = scope.where("week_of <= ?", params[:to]) if params[:to].present?
      @report = WeeklyExperiment::PilotReport.call(scope:)
    end

    def show
      prepare_show
    end

    def new
      @weekly_review = @pilot_profile.account.weekly_reviews.new(week_of: Date.current.beginning_of_week)
      @evidence_items = available_evidence
    end

    def create
      @weekly_review = @pilot_profile.account.weekly_reviews.new(weekly_review_params)
      evidence_ids = requested_evidence_ids
      evidence_items = @pilot_profile.account.evidence_items.where(id: evidence_ids)

      if evidence_ids.empty? || evidence_items.size != evidence_ids.size
        @weekly_review.errors.add(:evidence_items, "must be an explicit snapshot from the pilot account")
        @evidence_items = available_evidence
        return render :new, status: :unprocessable_content
      end

      WeeklyReview.transaction do
        @weekly_review.save!
        @weekly_review.evidence_items = evidence_items
      end
      redirect_to admin_weekly_review_path(@weekly_review), notice: "Weekly review created."
    rescue ActiveRecord::RecordInvalid
      @evidence_items = available_evidence
      render :new, status: :unprocessable_content
    end

    def analyze
      should_enqueue = @weekly_review.with_lock do
        next false unless analyzable?

        @weekly_review.update!(status: :analyzing)
        true
      end

      if should_enqueue
        WeeklyExperimentAnalysisJob.perform_later(
          @weekly_review.account_id,
          @weekly_review.id,
          Current.true_user.id
        )
        redirect_to admin_weekly_review_path(@weekly_review), notice: "Analysis enqueued."
      else
        redirect_to admin_weekly_review_path(@weekly_review), notice: "Analysis is already running or complete."
      end
    end

    def qualify
      result = @weekly_review.with_lock do
        if @weekly_review.status_qualified?
          :already_qualified
        elsif !@weekly_review.status_review_ready?
          :not_ready
        else
          qualify_outcome!
          :qualified
        end
      end

      if result == :not_ready
        prepare_show
        flash.now[:alert] = "Analysis must finish before qualification."
        render :show, status: :unprocessable_content
      else
        notice = result == :qualified ? "Outcome qualified. Delivery still requires confirmation." :
          "Outcome was already qualified."
        redirect_to admin_weekly_review_path(@weekly_review), notice:
      end
    rescue WeeklyExperiment::TrustValidator::UntrustedResponse => error
      prepare_show
      flash.now[:alert] = "Qualification blocked: #{error.message}"
      render :show, status: :unprocessable_content
    end

    def deliver
      delivery = WeeklyExperiment::Deliverer.call(
        review: @weekly_review,
        delivered_by: Current.true_user
      )
      redirect_to admin_weekly_review_path(@weekly_review),
        notice: "Recommendation queued for #{delivery.recipient}."
    rescue WeeklyExperiment::Deliverer::DeliveryError => error
      prepare_show
      flash.now[:alert] = error.message
      render :show, status: :unprocessable_content
    end

    def experiment_brief
      brief = @weekly_review.experiment_brief
      return redirect_to(admin_weekly_review_path(@weekly_review), alert: "No approved experiment brief exists.") unless brief

      filename = "#{@weekly_review.account.name.parameterize}-#{@weekly_review.week_of.iso8601}-experiment.md"
      send_data brief.content, filename:, type: "text/markdown", disposition: "attachment"
    end

    def record_outcome
      unless @weekly_review.terminal_decision&.action_approve?
        return redirect_to admin_weekly_review_path(@weekly_review),
          alert: "A customer outcome can be recorded only after approval."
      end

      @weekly_review.with_lock do
        outcome = @weekly_review.test_outcome || @weekly_review.build_test_outcome
        outcome.update!(test_outcome_params.merge(recorded_at: Time.current))
      end
      redirect_to admin_weekly_review_path(@weekly_review), notice: "Customer-provided outcome recorded."
    rescue ActiveRecord::RecordInvalid => error
      redirect_to admin_weekly_review_path(@weekly_review), alert: error.message
    end

    private

    def set_pilot_profile
      @pilot_profile = PilotProfile.includes(:account).find(params[:pilot_profile_id])
    end

    def set_weekly_review
      @weekly_review = WeeklyReview.includes(:account).find(params[:id])
    end

    def weekly_review_params
      params.require(:weekly_review).permit(:week_of)
    end

    def test_outcome_params
      params.require(:test_outcome).permit(:result, :notes)
    end

    def requested_evidence_ids
      params.require(:weekly_review).permit(evidence_item_ids: [])
        .fetch(:evidence_item_ids, [])
        .reject(&:blank?)
        .map(&:to_i)
        .uniq
    end

    def available_evidence
      @pilot_profile.account.evidence_items.includes(:competitor_program).order(captured_at: :desc)
    end

    def analyzable?
      return false if @weekly_review.status_analyzing? || @weekly_review.status_qualified?

      @weekly_review.status_collecting? || @weekly_review.status_failed? ||
        (@weekly_review.status_review_ready? && @weekly_review.selected_candidate_id.nil?)
    end

    def qualify_outcome!
      validate_persisted_grounding!
      winner = WeeklyExperiment::CandidateSelector.call(review: @weekly_review)
      @weekly_review.update!(
        status: :qualified,
        outcome_kind: winner ? :experiment : :no_recommendation,
        selected_candidate: winner,
        selection_reason: winner ? EXPERIMENT_SELECTION_REASON : QUIET_WEEK_SELECTION_REASON,
        reply_code: @weekly_review.reply_code.presence || SecureRandom.base58(10),
        prepared_at: @weekly_review.prepared_at.presence || Time.current
      )
    end

    def validate_persisted_grounding!
      payload = {
        "candidates" => @weekly_review.experiment_candidates.includes(:evidence_items).map do |candidate|
          {
            "lifecycle_stage" => candidate.lifecycle_stage,
            "observed" => candidate.observed,
            "inference" => candidate.inference,
            "alternative_explanation" => candidate.alternative_explanation,
            "evidence_item_ids" => candidate.evidence_item_ids
          }
        end
      }
      WeeklyExperiment::TrustValidator.call!(review: @weekly_review, payload:)
    end

    def prepare_show
      @evidence_items = @weekly_review.evidence_items.includes(:competitor_program).order(:captured_at)
      @analysis_runs = @weekly_review.analysis_runs.order(created_at: :desc)
      @candidates = @weekly_review.experiment_candidates.includes(:evidence_items).order(:position)
      @deterministic_winner = WeeklyExperiment::CandidateSelector.call(review: @weekly_review)
      @ai_calls = AiCall.for_account(@weekly_review.account)
        .where(purpose: "weekly_experiment_analysis")
      @ai_cost = @ai_calls.total_cost_usd
    end
  end
end
