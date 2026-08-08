---
title: "ADR 0011: Subscriptions — pay gem vs extending direct Stripe"
description: "OPEN — recurring billing via the pay gem or by extending the kernel's direct Stripe Checkout + webhooks integration"
category: decision
status: open
applies_to: [payments, stripe, subscriptions, pay, billing]
last_updated: 2026-07-19
---

# 0011 — Subscriptions: pay gem vs extending direct Stripe

**Status:** open
**Date:** 2026-07-19

## Context

**Current reality:** direct Stripe integration — `stripe` gem, Stripe Checkout, a webhooks controller, a `Payment` model, and access gating via `Account#subscription_expires_at` (`paid?` / `subscription_expired?`) enforced by the `RequiresPaidAccess` and `SubscriptionAuthorization` concerns. See `docs/payments/overview.md`. This handles one-time payments and simple time-boxed access; it is not a subscription engine (no plan objects, proration, dunning, or customer portal wiring).

## Decision

Open. Candidates:

1. **`pay` gem** — maintained models for customers/subscriptions/charges across processors, webhook handling included. Buys a lot; brings its own schema and abstractions over the existing `Payment` model.
2. **Extend the direct integration** — add plans + Stripe Billing subscriptions and the customer portal onto the existing Checkout/webhook code. More code owned, zero impedance with the kernel's models.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Paddle/Lemon Squeezy as merchant of record | Different business decision (fees vs tax handling); can be layered later; the seam below keeps it possible. |

## Consequences / Invariant

Until decided: **all feature gating goes through the `Entitlement` seam** (`docs/patterns/entitlements.md`) — never scatter new `account.paid?` / `subscription_expires_at` checks. The seam is what makes either resolution (pay's models or extended Stripe) a contained swap. Don't add plan/subscription tables ad hoc.

**Revisit when:** the first app needs true recurring billing (monthly plans, upgrades, cancellation flows) — resolve this ADR first.
