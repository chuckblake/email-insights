---
title: "Entitlements"
description: "Plan features as data behind a single Entitlement.allows?(account, :feature) seam — wraps today's paid gate, ready for plans"
category: pattern
status: PATTERN
applies_to: [entitlements, plans, billing, gating, subscriptions, paid-access]
last_updated: 2026-07-19
---

# Entitlements

One seam — `Entitlement.allows?(account, :feature)` — through which every commercial gate flows. Phase 1 wraps the kernel's existing binary paid gate with zero schema; Phase 2 turns plan features into data when real plans arrive. Features gate through the seam from day one so the subscriptions build (ADR 0011) is a contained swap.

## When to use / when not to

- **Use when:** any feature is commercially gated ("Pro accounts get X"). Introduce the seam with the *first* gated feature — that's now.
- **Don't use when:** operational rollout or beta toggles — that's feature flags (ADR 0012). Flags are temporary and operational; entitlements are permanent and commercial. Never conflate them.
- **Related decisions:** [ADR 0011](../decisions/0011-subscriptions-pay-vs-direct-stripe.md) (open — the seam insulates against either outcome), [ADR 0012](../decisions/0012-feature-flags.md).

## Current reality (what you're wrapping)

Gating today is binary and time-based: `Account#subscription_expires_at` → `Account#paid?` / `#subscription_expired?`, enforced by two controller concerns:

- `app/controllers/concerns/requires_paid_access.rb` — strict gate; unpaid → redirect to `new_payment_path`.
- `app/controllers/concerns/subscription_authorization.rb` — expiry gate; expired → redirect to `settings_billing_path`.

Both exempt admins via `Current.true_user&.admin?`. These concerns stay; the seam goes *underneath* them.

## Data model

**Phase 1 — no schema.** A PORO:

```ruby
# app/services/entitlement.rb
class Entitlement
  # Features and the minimum access they require. Today access is binary
  # (:paid); when plans land these values become plan keys or move to data.
  FEATURES = {
    csv_import:   :paid,
    api_access:   :paid,
    basic_thing:  :free
  }.freeze

  def self.allows?(account, feature)
    requirement = FEATURES.fetch(feature) # unknown feature = programmer error; raise
    return true if requirement == :free
    account.present? && account.paid?
  end
end
```

**Phase 2 — plans as data** (build only when ADR 0011 resolves and real plans exist):

```ruby
create_table :plans do |t|
  t.string :key, null: false            # "free", "pro"
  t.string :name, null: false
  t.jsonb  :features, null: false, default: {}   # { "csv_import" => true, "seats" => 5 }
  t.integer :position, null: false, default: 0
  t.timestamps
end
add_index :plans, :key, unique: true

add_reference :accounts, :plan, foreign_key: true   # nullable; nil = legacy binary gate
```

`Entitlement.allows?` then reads `account.plan&.features` and falls back to the Phase 1 logic for plan-less accounts. **Call sites do not change.**

## Dependencies

- **Gems:** none in Phase 1. Phase 2: none new (plans are plain AR).
- **Kernel features assumed:** `Account#paid?`, the two paid-access concerns, admin scaffolding (Phase 2 plan CRUD).

## Bonding

- **Tenancy:** entitlements are account-level, always — never per-user.
- **Authorization:** gate specs are part of the unauthorized-action-is-a-failing-test invariant (ADR 0010): an unpaid account hitting a gated action must redirect, and the spec proves it.
- **Audit events (pending):** none in Phase 1; plan changes will emit events once the audit-log pattern lands.
- **Jobs:** jobs doing gated work re-check `Entitlement.allows?` after re-finding the account (subscription may have lapsed since enqueue).
- **UI slots:** Phase 1 none. Phase 2: admin plans index/show/_form + sidebar entry via the admin scaffolding recipe.

## Steps

1. Create `app/services/entitlement.rb` (Phase 1 PORO above) and register your feature key in `FEATURES`.
2. Add controller + view helpers:
   ```ruby
   # ApplicationController
   def require_entitlement(feature)
     return if Current.true_user&.admin?  # match existing concern behavior
     unless Entitlement.allows?(current_user&.account, feature)
       redirect_to settings_billing_path, alert: "Your plan doesn't include this feature."
     end
   end

   # helper, for view-level gating
   def entitled?(feature) = Entitlement.allows?(current_user&.account, feature)
   ```
3. Gate the feature: `before_action -> { require_entitlement(:csv_import) }` in its controllers; `entitled?(:csv_import)` around nav entries/buttons (hide or show an upgrade nudge — pick one and be consistent).
4. Leave `RequiresPaidAccess` / `SubscriptionAuthorization` call sites alone — migrate them to the seam opportunistically, not in this PR.
5. Tests (below); update this doc in the same PR.

## Tests

- Service spec: `allows?` per feature — paid account, unpaid account, expired account, nil account; unknown feature raises.
- Request spec per gated controller: unpaid account redirected with alert; paid account passes; admin exempt.
- One system spec: unpaid user sees the gate (or nudge) instead of the feature.

## Gotchas

1. **The whole value is the single seam.** A `account.paid?` check inside a new feature is a bonding violation — grep for it in review.
2. Nil account and admin exemption must behave exactly like the existing concerns, or gated pages start disagreeing with each other.
3. Don't build Phase 2 speculatively — plans-as-data without real plans is dead schema (see the extract-from-working-code rule).
4. Jobs enqueued while entitled can run after entitlement lapses — re-check in `perform`.

## Related patterns

- [csv-import-export.md](csv-import-export.md) — a typical gated feature
- `docs/payments/overview.md`, `docs/auth/accounts.md`
- ADRs [0011](../decisions/0011-subscriptions-pay-vs-direct-stripe.md), [0012](../decisions/0012-feature-flags.md)
