# Payments (Stripe Checkout)


## Architecture: use Stripe Checkout (hosted page) with a local Payment model

| Component | File | Role |
|-----------|------|------|
| `Payment` | `app/models/payment.rb` | Status tracking, activation, refunds |
| `PaymentsController` | `app/controllers/payments_controller.rb` | New/create, success/cancel pages |
| `StripeCheckoutService` | `app/services/stripe_checkout_service.rb` | Creates Stripe Checkout sessions |
| `Webhooks::StripeController` | `app/controllers/webhooks/stripe_controller.rb` | Receives Stripe events |
| `PaymentMailer` | `app/mailers/payment_mailer.rb` | Confirmation and refund emails |
| Stripe initializer | `config/initializers/stripe.rb` | Sets API key from credentials |

**Flow:** create pending Payment record -> redirect to Stripe Checkout -> handle completion via both success URL and webhook.

## Always implement dual activation paths (success URL + webhook)

Both the success page callback and the webhook can activate a payment. This handles the race where the webhook arrives before or after the user returns. Both paths must check `payment.pending?` before activating.

```ruby
# GOOD: success page verifies with Stripe API
def verify_and_activate_payment(session_id)
  payment = Payment.find_by(stripe_checkout_session_id: session_id)
  return unless payment&.pending?

  stripe_session = Stripe::Checkout::Session.retrieve(session_id)
  return unless stripe_session.payment_status == "paid"

  payment.update!(status: :completed, stripe_payment_intent_id: stripe_session.payment_intent)
  payment.activate!
rescue Stripe::StripeError => e
  Rails.logger.error "Failed to verify session #{session_id}: #{e.message}"
  Sentry.capture_exception(e) if defined?(Sentry)
end
```

The webhook handler does the same idempotent check (see [webhooks.md](webhooks.md)).

## Use StripeCheckoutService to wrap payment creation and Stripe call in a transaction

Controller stays thin -- just calls the service and redirects.

```ruby
# GOOD: controller delegates to service
def create
  checkout_session = StripeCheckoutService.new(
    account: Current.user.account, payer: Current.user
  ).create_session(success_url: success_payments_url, cancel_url: cancel_payments_url)
  redirect_to checkout_session.url, allow_other_host: true
rescue Stripe::StripeError => e
  redirect_to new_payment_path, alert: "Payment failed: #{e.message}"
end
```

The service wraps the local Payment record creation and Stripe session in a single transaction. See [external_apis.md](external_apis.md) for the full service object pattern.

## Use string-backed enums and constants on the Payment model

```ruby
class Payment < ApplicationRecord
  PRICE_CENTS = 3999
  ACCESS_MONTHS = 1
  REFUND_WINDOW_DAYS = 7

  enum :status, { pending: "pending", completed: "completed", refunded: "refunded" }
end
```

## Make `activate!` stack on existing subscriptions

```ruby
# GOOD: activation stacks, guard prevents double-activation
def activate!
  return unless completed?
  start_time = Time.current
  end_time = if account.subscription_expires_at&.future?
    account.subscription_expires_at + ACCESS_MONTHS.months
  else
    start_time + ACCESS_MONTHS.months
  end
  update!(access_starts_at: start_time, access_ends_at: end_time)
  account.update!(subscription_expires_at: end_time)
end
```

## Make `process_refund!` check for other active payments before revoking access

```ruby
# GOOD: doesn't blindly revoke — checks for other payments
def process_refund!
  return false unless refundable?
  update!(status: :refunded, refunded_at: Time.current)
  if account.payments.successful.where.not(id: id).none?
    account.update!(subscription_expires_at: nil)
  end
  true
end
```

## Associate payments with accounts, not users

The `payer` is the user who paid, but the subscription applies to the entire account. This supports team/multi-user accounts.

## Send payment emails from webhook handlers with `deliver_later`

Never from the success page. This ensures emails go out even if the user closes the browser.

```ruby
# GOOD: in webhook handler
PaymentMailer.confirmation(payment).deliver_later
```

```ruby
# BAD: synchronous from controller — blocks request, lost if browser closes
PaymentMailer.confirmation(@payment).deliver_now
```

## Include metadata linking Stripe to local records

Pass `account_id`, `payer_id`, and `payment_id` in the Checkout Session metadata. Store `stripe_checkout_session_id` and `stripe_payment_intent_id` on the local Payment record.

---

## Checklist

- [ ] `StripeCheckoutService` wraps all Stripe API calls (not in controller)
- [ ] Payment creation + Stripe session wrapped in a transaction
- [ ] Both success URL and webhook can activate (dual path, both idempotent)
- [ ] `Payment` model uses string-backed enum for status
- [ ] `activate!` stacks on existing subscription, guards against non-completed
- [ ] `process_refund!` checks for other active payments before revoking
- [ ] Payments belong to accounts (not users); `payer` tracks who paid
- [ ] Emails sent from webhook via `deliver_later`, never from success page
- [ ] Stripe metadata links session to local `account_id`, `payer_id`, `payment_id`
