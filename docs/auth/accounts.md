---
title: Accounts & Multi-Tenancy
description: Account-User model, subscription management, access control concerns, and registration flow
category: application
applies_to: [rails, multi-tenancy, accounts, subscriptions, access-control]
last_updated: 2026-03-13
---

# Accounts & Multi-Tenancy

## Data Model

```
Account
  ├── has_many :users
  ├── has_many :payments
  ├── name (string, required)
  └── subscription_expires_at (datetime, nullable)

User
  ├── belongs_to :account (autosave: true)
  ├── role: user(1) | admin(2)      # product meaning only (e.g. blog authors)
  ├── staff (boolean)               # operator access: admin panel, impersonation, paywall bypass
  ├── global_uuid (unique identifier across systems)
  ├── metadata (JSONB, default: {})
  ├── confirmed_at
  ├── has_many :user_consents (see docs/auth/consent.md)
  └── email_address (normalized: strip + downcase, unique)
```

## Key Files

| File | Purpose |
|------|---------|
| `app/models/account.rb` | Account model with subscription helpers |
| `app/models/user.rb` | User model with roles, tokens, account auto-creation |
| `app/models/current.rb` | Request-scoped current user/session |
| `app/controllers/registrations_controller.rb` | New account + user creation |
| `app/controllers/settings/account_controller.rb` | Account settings |
| `app/controllers/settings/billing_controller.rb` | Billing/subscription page |
| `app/controllers/concerns/subscription_authorization.rb` | Redirect if subscription expired |
| `app/controllers/concerns/requires_paid_access.rb` | Strict paid-only gate |
| `app/controllers/concerns/checks_subscription.rb` | Expiry warning flash |

## Account Auto-Creation

When a user registers without an existing account, one is created automatically:

```ruby
# User model — before_validation on create
def create_default_account
  self.account = Account.new(name: email_address.to_s.split("@").first.presence || "New Account")
end
```

`User.create_with_account(attrs)` is the standard factory method used by both registration and OAuth flows.

## Subscription Management

Subscriptions are time-based via `Account#subscription_expires_at`. No Stripe subscription API — just one-time payments that extend the expiry date.

### Account Methods

| Method | Returns | Purpose |
|--------|---------|---------|
| `paid?` | Boolean | `subscription_expires_at` is in the future |
| `subscription_expired?` | Boolean | `subscription_expires_at` is in the past |
| `days_until_expiry` | Integer or nil | Days remaining, `nil` if never subscribed |

## Access Control Concerns

Three concerns for gating features behind subscription status:

### `SubscriptionAuthorization`

Redirects to billing page if subscription has expired. Staff are exempt.

```ruby
class ProtectedController < ApplicationController
  include SubscriptionAuthorization
end
```

### `RequiresPaidAccess`

Strict gate — requires authentication AND active subscription. Redirects to payment page if not paid. Staff exempt.

```ruby
class PremiumController < ApplicationController
  include RequiresPaidAccess
end
```

### `ChecksSubscription`

Soft warning — shows a flash when subscription expires within 7 days. Does not block access.

```ruby
class DashboardController < ApplicationController
  include ChecksSubscription
end
```

## Settings Namespace

User account management lives under `/settings`:

| Route | Controller | Purpose |
|-------|-----------|---------|
| `/settings` | `settings/general` | Profile (name, email) |
| `/settings/account` | `settings/account` | Account name |
| `/settings/password` | `settings/password` | Change password |
| `/settings/preferences` | `settings/preferences` | User preferences (stub) |
| `/settings/billing` | `settings/billing` | Subscription status, payment history |

## Rules

- **Every user belongs to an account** — the association is `null: false` at the database level
- **Use `Current.user.account`** to access the current account in controllers/views
- **Staff bypass subscription checks** — the gating concerns exempt `Current.true_user&.staff?`; the `role` enum grants nothing here
- **Subscription is time-based** — extend `subscription_expires_at`, don't toggle a boolean
- **Use the access control concerns** — don't write custom subscription checks in controllers
