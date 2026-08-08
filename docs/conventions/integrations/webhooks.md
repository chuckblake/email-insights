# Webhook Handling


## Place webhook controllers in `app/controllers/webhooks/` with one controller per service

Route under `namespace :webhooks`. Each controller exposes a single `create` action.

```ruby
# config/routes.rb
namespace :webhooks do
  post "stripe", to: "stripe#create"
end
# => POST /webhooks/stripe
```

## Always verify webhook signatures before processing

Return `head :bad_request` on failure. Never trust unverified payloads. Store the signing secret in Rails credentials.

```ruby
# GOOD: full webhook controller structure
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
      Stripe::Webhook.construct_event(payload, sig_header, webhook_secret)
    rescue Stripe::SignatureVerificationError, JSON::ParserError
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
  end
end
```

```ruby
# BAD: no signature verification — anyone can forge this
def create
  event = JSON.parse(request.body.read)
  handle_event(event)
  head :ok
end
```

## Always skip `forgery_protection` and `require_authentication`

Webhook endpoints are called by external services, not browsers. Both skips are required.

## Always return `head :ok`, even for unhandled event types

```ruby
# BAD: Stripe retries forever on non-200
else
  head :unprocessable_entity
end
```

## Make every handler idempotent — check state before mutating

Webhooks arrive late, out of order, or multiple times. Find the local record by external ID, return early if already processed.

```ruby
# GOOD: idempotent handler
def handle_checkout_completed(session)
  payment = Payment.find_by(stripe_checkout_session_id: session.id)
  return unless payment
  return if payment.completed?   # already processed
  return unless payment.pending?  # wrong state

  payment.update!(status: :completed, stripe_payment_intent_id: session.payment_intent)
  payment.activate!
  PaymentMailer.confirmation(payment).deliver_later
end
```

```ruby
# BAD: no state check — duplicate webhooks cause duplicate emails and double-activation
def handle_checkout_completed(session)
  payment = Payment.find_by(stripe_checkout_session_id: session.id)
  payment.update!(status: :completed)
  payment.activate!
  PaymentMailer.confirmation(payment).deliver_later
end
```

## Return 200 immediately — offload slow side effects to background jobs

Do the event dispatch inline. Only offload slow work (emails, activations) to jobs.

```ruby
# BAD: no immediate 200, Stripe times out
def create
  HandleStripeEventJob.perform_later(request.body.read)
end
```

## Pair webhook handlers with a recovery job for missed webhooks

Query for stale pending records and verify status directly with the external API.

```ruby
# GOOD: catches records stuck in pending
class VerifyPendingPaymentsJob < ApplicationJob
  def perform
    Payment.pending.where("created_at < ?", 1.hour.ago).find_each do |payment|
      next unless payment.stripe_checkout_session_id.present?
      session = Stripe::Checkout::Session.retrieve(payment.stripe_checkout_session_id)
      case session.payment_status
      when "paid" then activate_payment(payment, session)
      when "unpaid" then cleanup_expired_payment(payment, session)
      end
    rescue Stripe::InvalidRequestError => e
      Rails.logger.error "Verify failed for payment #{payment.id}: #{e.message}"
    end
  end
end
```

---

## Checklist

- [ ] Controller lives in `app/controllers/webhooks/` with `Webhooks` module namespace
- [ ] Single `create` action per controller
- [ ] `skip_forgery_protection` and `skip_before_action :require_authentication` declared
- [ ] Signature verified before any processing; `head :bad_request` on failure
- [ ] Signing secret stored in Rails credentials
- [ ] `head :ok` returned after processing, including for unknown event types
- [ ] Every handler checks record state before mutating (idempotent)
- [ ] Recovery job exists to catch records stuck in pending state
