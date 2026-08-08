---
title: Payments and Subscriptions
description: One-time Stripe Checkout payment flow with webhook and fallback activation paths
category: application
applies_to: [rails, stripe, payments, webhooks]
last_updated: 2026-03-13
---

# Payments & Subscriptions (Stripe)

## Overview

One-time payment flow via Stripe Checkout. Subscription managed via `Account#subscription_expires_at` — no recurring billing, no Stripe subscriptions API.

## Architecture

```
PaymentsController#create
  → StripeCheckoutService.new(...).create_session(...)
    → Creates Payment (pending) in DB
    → Creates Stripe::Checkout::Session
    → Redirects user to Stripe Checkout
  → User pays on Stripe
  → Two activation paths:
    1. Webhooks::StripeController (primary — server-to-server)
    2. PaymentsController#success (fallback — verifies session client-side)
  → Payment marked completed, account subscription extended
```

## Key Files

| File | Purpose |
|------|---------|
| `app/models/payment.rb` | Payment model with `activate!`, `process_refund!`, `refundable?` |
| `app/services/stripe_checkout_service.rb` | Creates Stripe Checkout sessions + local Payment records |
| `app/controllers/payments_controller.rb` | Customer-facing: new, create, success, cancel |
| `app/controllers/webhooks/stripe_controller.rb` | Stripe webhook handler |
| `app/controllers/admin/payments_controller.rb` | Admin: index, show, refund |
| `app/controllers/settings/billing_controller.rb` | User billing page |
| `app/mailers/payment_mailer.rb` | Confirmation + refund emails |
| `app/jobs/verify_pending_payments_job.rb` | Hourly recovery of stuck payments |

## Payment Model

### Constants (CUSTOMIZE PER APP)

```ruby
PRICE_CENTS = 0        # Set your price in cents (e.g. 3999 = $39.99)
ACCESS_MONTHS = 1      # How many months of access per payment
REFUND_WINDOW_DAYS = 7 # Days after purchase a refund is allowed
```

### Statuses

| Status | Meaning |
|--------|---------|
| `pending` | Checkout session created, payment not yet completed |
| `completed` | Stripe confirmed payment, access activated |
| `refunded` | Admin processed refund, access revoked |

### Key Methods

- `activate!` — Sets access period, extends `Account#subscription_expires_at`
- `process_refund!` — Marks refunded, revokes access if no other active payments
- `refundable?` — True if completed and within `REFUND_WINDOW_DAYS` of `access_starts_at`

## Controller Concerns

Three concerns for gating access behind payment:

| Concern | Behavior | Use When |
|---------|----------|----------|
| `SubscriptionAuthorization` | Redirects to billing if subscription expired (admins exempt) | Pages that need active subscription |
| `ChecksSubscription` | Flash warning when ≤7 days remain | Pages where you want expiry warnings |
| `RequiresPaidAccess` | Strict gate: must be authenticated + have active subscription | Premium-only features |

```ruby
class PremiumController < ApplicationController
  include RequiresPaidAccess  # strict gate
end

class DashboardController < ApplicationController
  include ChecksSubscription  # soft warning
end
```

## Webhook Flow

The webhook handler (`Webhooks::StripeController`) handles:

1. **`checkout.session.completed`** — Activates payment, sends confirmation email
2. **`charge.refunded`** — Processes refund, sends refund email

The handler is idempotent — if the success page already activated the payment, the webhook skips it.

## Stripe Credentials

Per-environment in `credentials/{env}.yml.enc`:

```yaml
stripe:
  api_key: sk_...
  webhook_secret: whsec_...
```

## Dual Activation Safety

Payments can be activated by either the webhook or the success page redirect. This prevents lost payments when one path fails:

1. **Webhook** (primary): Stripe sends POST to `/webhooks/stripe`
2. **Success page** (fallback): `PaymentsController#success` verifies session via Stripe API
3. **Background job** (safety net): `VerifyPendingPaymentsJob` runs hourly, catches any payments stuck in pending for >1 hour

All three paths are idempotent — calling `activate!` on an already-completed payment is a no-op.

## Admin

Admin can view all payments at `/admin/payments` and issue refunds from the payment detail page. Refunds:

1. Create `Stripe::Refund` via Stripe API
2. Update local Payment record via `process_refund!`
3. Revoke account access if no other active payments remain

## Rules

- **Never create Stripe objects without a local record first** — always create `Payment` (pending) before `Stripe::Checkout::Session`
- **Always use `StripeCheckoutService`** — don't create checkout sessions directly
- **Webhook handler must be idempotent** — check payment status before activating
- **Price is always in cents** — `amount_cents`, never dollars
- **No recurring billing** — one-time payments only, extend `subscription_expires_at`
- **Refunds go through admin** — no self-service refund; user contacts support
