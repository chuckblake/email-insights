class MondayExperimentMailerPreview < ActionMailer::Preview
  def weekly_review
    MondayExperimentMailer.with(recommendation_delivery: experiment_delivery).weekly_review
  end

  def no_recommendation
    delivery = RecommendationDelivery.joins(:weekly_review)
      .where(weekly_reviews: { outcome_kind: WeeklyReview.outcome_kinds.fetch("no_recommendation") })
      .first!
    MondayExperimentMailer.with(recommendation_delivery: delivery).weekly_review
  end

  private

  def experiment_delivery
    RecommendationDelivery.joins(:weekly_review)
      .where(weekly_reviews: { outcome_kind: WeeklyReview.outcome_kinds.fetch("experiment") })
      .first!
  end
end
