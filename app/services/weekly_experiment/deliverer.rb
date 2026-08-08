# frozen_string_literal: true

class WeeklyExperiment::Deliverer
  class DeliveryError < StandardError; end

  def self.call(review:, delivered_by:)
    new(review:, delivered_by:).call
  end

  def initialize(review:, delivered_by:)
    @review = review
    @delivered_by = delivered_by
  end

  def call
    review.with_lock do
      sequence = delivery_sequence
      existing_delivery = review.recommendation_deliveries.find_by(sequence:)
      return existing_delivery if existing_delivery

      validate_delivery!(sequence)
      delivery = review.recommendation_deliveries.create!(
        sequence:,
        recipient: pilot_profile.lifecycle_lead_email,
        enqueued_at: Time.current,
        enqueued_by: delivered_by
      )
      MondayExperimentMailer.with(recommendation_delivery: delivery).weekly_review.deliver_later
      review.update!(status: :delivery_enqueued)
      delivery
    end
  end

  private

  attr_reader :review, :delivered_by

  def delivery_sequence
    review.candidate_revision.present? ? 2 : 1
  end

  def validate_delivery!(sequence)
    unless review.status_qualified? || review.status_delivery_enqueued?
      raise DeliveryError, "the weekly outcome must be qualified before delivery"
    end
    raise DeliveryError, "an active pilot profile is required" unless pilot_profile&.status_active?
    raise DeliveryError, "a staff operator must confirm delivery" unless delivered_by&.staff?
    unless review.outcome_kind_experiment? || review.outcome_kind_no_recommendation?
      raise DeliveryError, "a qualified experiment or no-recommendation outcome is required"
    end
    if review.outcome_kind_experiment? && review.selected_candidate.nil?
      raise DeliveryError, "the qualified experiment is missing its selected candidate"
    end
    if sequence == 2 && review.recommendation_deliveries.where(sequence: 1).none?
      raise DeliveryError, "the initial recommendation must be delivered before a revision"
    end
  end

  def pilot_profile
    @pilot_profile ||= review.account.pilot_profile
  end
end
