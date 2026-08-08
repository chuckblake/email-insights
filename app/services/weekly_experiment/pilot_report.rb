# frozen_string_literal: true

class WeeklyExperiment::PilotReport
  Result = Data.define(:verdict, :metrics, :reasons, :gates)

  HARD_STOP_REASONS = {
    approvals: "Fewer than 3 of 10 customer-weeks reached approval after the improvement opportunity.",
    artifacts: "No approved experiment briefs were created.",
    budget: "No pilot team paid or set aside budget."
  }.freeze

  def self.call(scope:)
    new(scope:).call
  end

  def initialize(scope:)
    @reviews = scope.includes(
      { account: :pilot_profile },
      :recommendation_decisions,
      :candidate_revision,
      :experiment_brief
    ).to_a
  end

  def call
    calculated_metrics = metrics
    calculated_gates = gates(calculated_metrics)
    hard_stops = hard_stop_reasons(calculated_metrics)
    failed_gates = gate_reasons(calculated_gates)
    verdict = if hard_stops.any?
      :stop
    elsif calculated_gates.values.all?
      :proceed
    else
      :reframe
    end

    Result.new(
      verdict:,
      metrics: calculated_metrics,
      reasons: (hard_stops + failed_gates).uniq,
      gates: calculated_gates
    )
  end

  private

  attr_reader :reviews

  def metrics
    approvals = terminal_approvals
    review_times = latest_decisions.filter_map(&:review_seconds).sort
    profiles = reviews.filter_map { |review| review.account.pilot_profile }.uniq(&:id)
    {
      teams: reviews.map(&:account_id).uniq.size,
      customer_weeks: reviews.size,
      quiet_weeks: reviews.count(&:outcome_kind_no_recommendation?),
      terminal_approvals: approvals.size,
      approved_or_improved: reviews.count { |review| approved_or_improved?(review) },
      revised_awaiting_final_decision: reviews.count { |review| revised_awaiting?(review) },
      teams_approving_both_weeks: teams_approving_both_weeks(approvals),
      new_or_reframed_ratio: ratio(approvals.count(&:judged_new_or_reframed?), approvals.size),
      experiment_briefs: reviews.count { |review| review.experiment_brief.present? },
      artifact_within_seven_days_ratio: artifact_ratio(approvals),
      median_review_seconds: median(review_times),
      maximum_review_seconds: review_times.max,
      teams_paid_or_budgeted: profiles.count(&:paid_or_budgeted?),
      teams_asking_to_continue: profiles.count(&:asked_to_continue?)
    }
  end

  def gates(metric)
    {
      complete: metric[:teams] == 5 && metric[:customer_weeks] == 10,
      engagement: metric[:approved_or_improved] >= 6,
      repeat_approval: metric[:teams_approving_both_weeks] >= 3,
      novelty: metric[:new_or_reframed_ratio] >= 0.5,
      handoff: metric[:artifact_within_seven_days_ratio] >= 0.5,
      median_usability: metric[:median_review_seconds].present? && metric[:median_review_seconds] < 300,
      maximum_usability: metric[:maximum_review_seconds].present? && metric[:maximum_review_seconds] <= 600,
      budget: metric[:teams_paid_or_budgeted] >= 2,
      continuation: metric[:teams_asking_to_continue] >= 3
    }
  end

  def hard_stop_reasons(metric)
    reasons = []
    reasons << HARD_STOP_REASONS[:approvals] if metric[:terminal_approvals] < 3
    reasons << HARD_STOP_REASONS[:artifacts] if metric[:experiment_briefs].zero?
    reasons << HARD_STOP_REASONS[:budget] if metric[:teams_paid_or_budgeted].zero?
    reasons
  end

  def gate_reasons(gate)
    reasons = []
    reasons << "Pilot cohort was not exactly 5 teams and 10 customer-weeks." unless gate[:complete]
    reasons << "Fewer than 6 customer-weeks reached Approve or Improve." unless gate[:engagement]
    reasons << "Fewer than 3 teams approved in both weeks." unless gate[:repeat_approval]
    reasons << "Fewer than half of approved cards were judged new or meaningfully reframed." unless gate[:novelty]
    reasons << "Fewer than half of approvals produced a brief within seven days." unless gate[:handoff]
    reasons << "Median review time was not under 5 minutes." unless gate[:median_usability]
    reasons << "Maximum review time exceeded 10 minutes." unless gate[:maximum_usability]
    reasons << "Fewer than 2 teams paid or set aside budget." unless gate[:budget]
    reasons << "Fewer than 3 teams asked to continue." unless gate[:continuation]
    reasons
  end

  def latest_decisions
    @latest_decisions ||= reviews.filter_map do |review|
      review.recommendation_decisions.max_by(&:sequence)
    end
  end

  def terminal_approvals
    @terminal_approvals ||= latest_decisions.select(&:action_approve?)
  end

  def approved_or_improved?(review)
    review.recommendation_decisions.any? { |decision| decision.action_approve? || decision.action_improve? }
  end

  def revised_awaiting?(review)
    review.candidate_revision.present? && review.terminal_decision.nil?
  end

  def teams_approving_both_weeks(approvals)
    approval_review_ids = approvals.map(&:weekly_review_id)
    reviews.select { |review| approval_review_ids.include?(review.id) }
      .group_by(&:account_id)
      .count { |_account_id, account_reviews| account_reviews.size >= 2 }
  end

  def artifact_ratio(approvals)
    on_time = approvals.count do |approval|
      brief = reviews.find { |review| review.id == approval.weekly_review_id }&.experiment_brief
      brief && brief.created_at.between?(approval.decided_at, approval.decided_at + 7.days)
    end
    ratio(on_time, approvals.size)
  end

  def ratio(numerator, denominator)
    denominator.zero? ? 0.0 : numerator.to_f / denominator
  end

  def median(values)
    return if values.empty?

    middle = values.length / 2
    values.length.odd? ? values[middle] : (values[middle - 1] + values[middle]) / 2.0
  end
end
