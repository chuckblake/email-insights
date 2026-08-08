module WeeklyExperimentPayloads
  def valid_weekly_experiment_payload(review)
    welcome_evidence, post_purchase_evidence = review.evidence_items.order(:id).to_a

    {
      "candidates" => [
        candidate_payload(
          title: "Teach before the first offer",
          lifecycle_stage: "Welcome",
          observed: "The welcome sequence added a second educational message.",
          evidence_item_ids: [ welcome_evidence.id ]
        ),
        candidate_payload(
          title: "Move education ahead of replenishment",
          lifecycle_stage: "Post-purchase",
          observed: "Product education moved ahead of the repeat-purchase offer.",
          evidence_item_ids: [ post_purchase_evidence.id ]
        )
      ]
    }
  end

  private

  def candidate_payload(title:, lifecycle_stage:, observed:, evidence_item_ids:)
    {
      "title" => title,
      "lifecycle_stage" => lifecycle_stage,
      "observed" => observed,
      "inference" => "Education may reduce uncertainty before a purchase decision.",
      "alternative_explanation" => "The sequence may have changed for editorial reasons.",
      "confidence" => "medium",
      "customer_relevance" => "The customer wants to improve repeat purchase behavior.",
      "hypothesis" => "Adding education before the offer will increase qualified repeat purchases.",
      "audience" => "New subscribers who have not purchased",
      "trigger" => "Two days after signup",
      "bounded_change" => "Add one educational message before the existing offer.",
      "exclusions" => [ "Existing customers", "Recent purchasers" ],
      "primary_metric" => "90-day repeat purchase rate",
      "guardrails" => [ "Unsubscribe rate", "Complaint rate" ],
      "duration_or_sample_rule" => "Run for 14 days or 500 recipients per variant.",
      "kill_condition" => "Stop if complaint rate exceeds the current baseline.",
      "expected_effect" => "A clearer path to the next purchase decision.",
      "evidence_score" => 2,
      "novelty_score" => 2,
      "relevance_score" => 2,
      "durable_learning" => true,
      "evidence_item_ids" => evidence_item_ids
    }
  end
end
