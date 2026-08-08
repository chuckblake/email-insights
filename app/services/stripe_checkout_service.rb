# frozen_string_literal: true

class StripeCheckoutService
  # Raised when checkout is attempted before the app's pricing is configured.
  class NotConfiguredError < StandardError; end

  def initialize(account:, payer:)
    @account = account
    @payer = payer
  end

  def create_session(success_url:, cancel_url:)
    # Stripe rejects unit_amount: 0 — the template ships PRICE_CENTS = 0 as a
    # placeholder, so fail loudly with the fix instead of a cryptic Stripe error.
    if Payment::PRICE_CENTS <= 0
      raise NotConfiguredError,
        "Payment::PRICE_CENTS is #{Payment::PRICE_CENTS} — set your price in app/models/payment.rb before enabling payments"
    end

    session = nil

    Payment.transaction do
      # Create initial payment record
      payment = create_payment_record

      # Create Stripe session with payment metadata
      session = create_stripe_session(
        success_url: success_url,
        cancel_url: cancel_url,
        payment_id: payment.id
      )

      # Update payment with session ID
      payment.update!(stripe_checkout_session_id: session.id)
    end

    session
  end

  private

  attr_reader :account, :payer

  def create_payment_record
    account.payments.create!(
      payer: payer,
      amount_cents: Payment::PRICE_CENTS,
      currency: "usd",
      access_months: Payment::ACCESS_MONTHS,
      status: :pending
    )
  end

  def create_stripe_session(success_url:, cancel_url:, payment_id:)
    Stripe::Checkout::Session.create(
      customer_email: payer.email_address,
      mode: "payment",
      line_items: [line_item],
      success_url: append_session_id(success_url),
      cancel_url: cancel_url,
      allow_promotion_codes: true,
      metadata: {
        account_id: account.id,
        payer_id: payer.id,
        payment_id: payment_id
      }
    )
  end

  def line_item
    {
      price_data: {
        currency: "usd",
        product_data: {
          # CUSTOMIZE PER APP: Set your product name and description
          name: "EmailInsights Premium Access",
          description: "#{Payment::ACCESS_MONTHS} months of full access"
        },
        unit_amount: Payment::PRICE_CENTS
      },
      quantity: 1
    }
  end

  def append_session_id(url)
    separator = url.include?("?") ? "&" : "?"
    "#{url}#{separator}session_id={CHECKOUT_SESSION_ID}"
  end
end
