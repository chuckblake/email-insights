---
title: "Architecture Decision Records"
description: "Stack-level decisions — accepted, open, and superseded — that agents must check before proposing changes"
category: decision
applies_to: [decisions, adr, architecture, stack, gems]
last_updated: 2026-07-19
---

# Architecture Decision Records

Numbered, dated records of stack-level decisions: which gems, which architecture, which trade-offs. One decision per file, `NNNN-slug.md`, using [_template.md](_template.md).

**Relationship to root `DECISIONS.md`:** that file is the app's running log for product/domain decisions as they happen. This directory holds the durable stack ADRs the app inherited from the template plus any stack decisions the app makes itself (resolving an open ADR here should also get a line in `DECISIONS.md`).

## Statuses

| Status | Meaning |
|--------|---------|
| **accepted** | Decided. Don't relitigate without new facts; propose a superseding ADR if you have them. |
| **open** | Not decided. The ADR records the current reality, the options, any recorded lean, and the invariant to preserve meanwhile. |
| **superseded** | Replaced — the ADR points at its successor. |

## How agents should use these

1. **Before proposing a stack change** (new gem, swapped library, new architecture layer): check for an accepted ADR. If one covers it, follow it — or write a superseding ADR with the new evidence, don't just diverge.
2. **Before building a feature that touches an open ADR** (accounts, authorization, subscriptions, flags, PII): read the ADR and preserve its stated invariant. Don't resolve an open ADR implicitly by shipping code that forecloses it.
3. **When resolving an open ADR:** update the ADR's status and Decision section in the same PR as the implementing code, and note it in `DECISIONS.md`.

## Index

| # | Decision | Status |
|---|----------|--------|
| [0001](0001-rspec-over-minitest.md) | RSpec over Minitest | accepted |
| [0002](0002-postgresql.md) | PostgreSQL as the only database | accepted |
| [0003](0003-importmap-no-bundler.md) | Importmap, no JS bundler | accepted |
| [0004](0004-custom-auth-over-devise.md) | Custom auth over Devise | accepted |
| [0005](0005-hand-rolled-admin.md) | Hand-rolled admin over Administrate/Avo | accepted |
| [0006](0006-solid-trifecta-over-redis-sidekiq.md) | Solid trifecta over Redis/Sidekiq | accepted |
| [0007](0007-kaminari-over-pagy.md) | Kaminari over Pagy | accepted |
| [0008](0008-posthog-sentry-over-ahoy-blazer.md) | PostHog + Sentry over Ahoy/Blazer | accepted |
| [0009](0009-membership-multi-account.md) | Membership multi-account + account switcher | **open** |
| [0010](0010-authorization-mechanism.md) | Authorization mechanism | **open** |
| [0011](0011-subscriptions-pay-vs-direct-stripe.md) | Subscriptions: pay gem vs direct Stripe | **open** |
| [0012](0012-feature-flags.md) | Feature flags: Flipper vs hand-rolled | **open** |
| [0013](0013-pii-encryption-scope.md) | PII encryption scope | **open** |
