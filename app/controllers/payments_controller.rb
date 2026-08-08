# frozen_string_literal: true

class PaymentsController < ApplicationController
  before_action :require_account, only: [:new, :create]

  def new
    @account = Current.user.account
    @show_renewal = @account.subscription_expired?

    # Store return URL in session for post-payment redirect.
    # Only internal paths are allowed — a full URL here would be an open
    # redirect (attacker-supplied ?return_to=https://evil.com rendered as a link).
    if (return_to = safe_return_path(params[:return_to]))
      session[:payment_return_to] = return_to
    end
  end

  def create
    checkout_session = StripeCheckoutService.new(
      account: Current.user.account,
      payer: Current.user
    ).create_session(
      success_url: success_payments_url,
      cancel_url: cancel_payments_url
    )

    redirect_to checkout_session.url, allow_other_host: true
  rescue StripeCheckoutService::NotConfiguredError => e
    Rails.logger.error e.message
    Sentry.capture_exception(e) if defined?(Sentry)
    redirect_to new_payment_path, alert: "Payments are not configured yet."
  rescue Stripe::StripeError => e
    redirect_to new_payment_path, alert: "Payment failed: #{e.message}"
  end

  def success
    @account = Current.user.account

    # Verify and activate payment immediately if session_id present
    verify_and_activate_payment(params[:session_id]) if params[:session_id].present?

    @payment = @account.payments.successful.order(created_at: :desc).first

    # Redirect to stored return URL if present
    @return_url = session.delete(:payment_return_to)
  end

  def cancel
    @return_url = session[:payment_return_to]
  end

  private

  # Accept only same-app paths ("/billing"), never absolute ("https://…") or
  # protocol-relative ("//evil.com") URLs.
  def safe_return_path(value)
    return nil if value.blank?
    return nil unless value.start_with?("/")
    return nil if value.start_with?("//")

    value
  end

  def require_account
    return if Current.user.account.present?

    redirect_to settings_account_path, alert: "Please create an account before purchasing"
  end

  def verify_and_activate_payment(session_id)
    payment = Payment.find_by(stripe_checkout_session_id: session_id)
    return unless payment&.pending?

    stripe_session = Stripe::Checkout::Session.retrieve(session_id)
    return unless stripe_session.payment_status == "paid"

    payment.update!(
      status: :completed,
      stripe_payment_intent_id: stripe_session.payment_intent
    )
    payment.activate!
  rescue Stripe::StripeError => e
    Rails.logger.error "Failed to verify Stripe session #{session_id}: #{e.message}"
    Sentry.capture_exception(e) if defined?(Sentry)
  end
end
