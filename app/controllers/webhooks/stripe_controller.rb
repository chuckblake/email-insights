# frozen_string_literal: true

module Webhooks
  class StripeController < ApplicationController
    skip_forgery_protection
    skip_before_action :require_authentication

    def create
      payload = request.body.read
      sig_header = request.env["HTTP_STRIPE_SIGNATURE"]

      event = construct_event(payload, sig_header)
      return head :bad_request unless event

      handle_event(event)
      head :ok
    end

    private

    def construct_event(payload, sig_header)
      Stripe::Webhook.construct_event(
        payload,
        sig_header,
        webhook_secret
      )
    rescue Stripe::SignatureVerificationError, JSON::ParserError => e
      # A signature failure is either a misconfigured webhook secret or someone
      # probing the endpoint — both worth seeing, never worth swallowing silently.
      Rails.logger.warn "Stripe webhook rejected: #{e.class}: #{e.message}"
      Sentry.capture_exception(e) if defined?(Sentry)
      nil
    end

    def webhook_secret
      Rails.application.credentials.dig(:stripe, :webhook_secret)
    end

    def handle_event(event)
      case event.type
      when "checkout.session.completed"
        handle_checkout_completed(event.data.object)
      when "charge.refunded"
        handle_refund(event.data.object)
      end
    end

    def handle_checkout_completed(session)
      payment = Payment.find_by(stripe_checkout_session_id: session.id)
      return unless payment

      # Idempotent: skip if already completed (success page may have activated first)
      if payment.completed?
        Rails.logger.info "Webhook skipped: Payment #{payment.id} already completed"
        return
      end

      return unless payment.pending?

      payment.update!(
        status: :completed,
        stripe_payment_intent_id: session.payment_intent
      )

      payment.activate!
      PaymentMailer.confirmation(payment).deliver_later
    end

    def handle_refund(charge)
      payment = Payment.find_by(stripe_payment_intent_id: charge.payment_intent)
      return unless payment&.completed?
      return unless charge.refunded

      payment.process_refund!
      PaymentMailer.refund_confirmation(payment).deliver_later
    end
  end
end
