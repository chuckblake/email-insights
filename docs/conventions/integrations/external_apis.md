# External API Integration


## Always test API params in `rails runner` before building the integration

Gem versions change param names between major releases. Docs and AI training data lag behind. The only source of truth is calling the API.

```bash
# GOOD: verify params actually work before writing service code
bin/rails runner "
  c = Stripe::Coupon.create({ duration: 'once', name: 'Test', percent_off: 25.0 })
  puts 'Coupon: ' + c.id
  Stripe::Coupon.delete(c.id)
"
```

```ruby
# BAD: build full integration from docs, discover wrong param names at runtime
# buried inside controller rescue blocks — hours of debugging
```

## Wrap every external API call in a service object

Never call external APIs directly from controllers. Service objects in `app/services/` accept domain objects, expose one or two public methods, and keep API-specific params in private methods.

```ruby
# GOOD: app/services/stripe_checkout_service.rb
class StripeCheckoutService
  def initialize(account:, payer:)
    @account = account
    @payer = payer
  end

  def create_session(success_url:, cancel_url:)
    session = nil
    Payment.transaction do
      payment = create_payment_record
      session = create_stripe_session(
        success_url: success_url, cancel_url: cancel_url,
        payment_id: payment.id
      )
      payment.update!(stripe_checkout_session_id: session.id)
    end
    session
  end
end
```

```ruby
# BAD: API calls directly in the controller
class PaymentsController < ApplicationController
  def create
    session = Stripe::Checkout::Session.create(
      customer_email: Current.user.email_address,
      mode: "payment",
      line_items: [{ price_data: { currency: "usd", unit_amount: 2999,
                      product_data: { name: "Premium" } }, quantity: 1 }],
      success_url: success_payments_url
    )
    redirect_to session.url, allow_other_host: true
  end
end
```

## Store all API keys in Rails credentials, never ENV vars

```ruby
# GOOD: config/initializers/stripe.rb
Stripe.api_key = Rails.application.credentials.dig(:stripe, :api_key)
```

```ruby
# BAD: ENV vars or config files
Stripe.api_key = ENV["STRIPE_API_KEY"]
```

## Rescue specific API error classes, not StandardError

| Layer | Rescue | Action |
|-------|--------|--------|
| Controller | Gem's top-level error (e.g., `Stripe::StripeError`) | Redirect with flash message |
| Background job | Specific subclass (e.g., `Stripe::InvalidRequestError`) | Log + report to Sentry |
| Catch-all | Never `StandardError` for API errors | Let unexpected errors propagate |

```ruby
# GOOD: controller rescues specific error, redirects with message
def create
  checkout_session = StripeCheckoutService.new(
    account: Current.user.account, payer: Current.user
  ).create_session(success_url: success_payments_url, cancel_url: cancel_payments_url)
  redirect_to checkout_session.url, allow_other_host: true
rescue Stripe::StripeError => e
  redirect_to new_payment_path, alert: "Payment failed: #{e.message}"
end
```

```ruby
# GOOD: background job rescues specific subclass, logs
def verify_payment(payment)
  session = Stripe::Checkout::Session.retrieve(payment.stripe_checkout_session_id)
  # ...
rescue Stripe::InvalidRequestError => e
  Rails.logger.error "Failed to verify payment #{payment.id}: #{e.message}"
  Sentry.capture_exception(e) if defined?(Sentry)
end
```

```ruby
# BAD: rescuing StandardError hides real bugs
rescue StandardError => e
  redirect_to root_path, alert: "Something went wrong"
end
```

## Make all external API operations idempotent

External APIs can be called multiple times (retries, webhooks arriving after success pages). Always check current state before mutating.

---

## Checklist

- [ ] Tested actual API params in `rails runner` before building the integration
- [ ] API calls wrapped in a service object under `app/services/`
- [ ] Service accepts domain objects (account, user), not raw IDs
- [ ] API keys stored in `Rails.application.credentials`, not ENV
- [ ] Credential configured in `config/initializers/`
- [ ] Controller rescues gem-specific error class, not `StandardError`
- [ ] Background jobs rescue specific subclasses and log to Sentry
- [ ] Operations are idempotent (check state before mutating)
