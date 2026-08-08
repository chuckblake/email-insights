# frozen_string_literal: true

class VerifyPendingPaymentsJob < ApplicationJob
  queue_as :default

  # Run hourly to catch payments stuck in pending state
  # (webhook failed, success page failed, etc.)
  def perform
    Payment.pending.where("created_at < ?", 1.hour.ago).find_each do |payment|
      verify_payment(payment)
    end
  end

  private

  def verify_payment(payment)
    return unless payment.stripe_checkout_session_id.present?

    session = Stripe::Checkout::Session.retrieve(payment.stripe_checkout_session_id)

    case session.payment_status
    when "paid"
      activate_payment(payment, session)
    when "unpaid", "no_payment_required"
      cleanup_expired_payment(payment, session)
    end
  rescue Stripe::InvalidRequestError => e
    Rails.logger.error "VerifyPendingPaymentsJob: Failed to verify payment #{payment.id}: #{e.message}"
  end

  def activate_payment(payment, session)
    # Idempotency guard: the Stripe webhook (or an overlapping run of this
    # job) can complete the payment between the pending-scope query and this
    # update. Re-check status under a row lock so a double activation can't
    # double-extend the subscription or double-send the confirmation email.
    payment.with_lock do
      if payment.pending?
        payment.update!(
          status: :completed,
          stripe_payment_intent_id: session.payment_intent
        )
        payment.activate!

        PaymentMailer.confirmation(payment).deliver_later
        Rails.logger.info "VerifyPendingPaymentsJob: Recovered pending payment #{payment.id}"
      end
    end
  end

  def cleanup_expired_payment(payment, session)
    return unless session.status == "expired"

    payment.destroy
    Rails.logger.info "VerifyPendingPaymentsJob: Cleaned up expired payment #{payment.id}"
  end
end
