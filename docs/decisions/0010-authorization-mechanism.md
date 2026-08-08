---
title: "ADR 0010: Authorization mechanism"
description: "OPEN — Pundit with verify_authorized vs a hand-rolled policy convention; either way, an unauthorized action is a failing test"
category: decision
status: open
applies_to: [authorization, pundit, policies, security]
last_updated: 2026-07-19
---

# 0010 — Authorization mechanism

**Status:** open
**Date:** 2026-07-19

## Context

**Current reality:** there is no policy layer. Authorization is (a) scoped queries — `current_account.things.find(...)` is the policy, per `docs/conventions/domain/authorization_patterns.md`; (b) the `AdminConstraint` route guard for `/admin`; (c) paid-access gates (`RequiresPaidAccess`, `SubscriptionAuthorization` concerns). This covers a 1:1-account kernel fine, but has no vocabulary for per-record rules ("only the assignee can close") or per-role rules once Membership (ADR 0009) lands.

## Decision

Open. Two candidates:

1. **Pundit with `verify_authorized`** — policy classes per model, controller-enforced coverage (`after_action :verify_authorized` makes a *missing* policy call an error). Proven, agents know it, coverage is mechanical.
2. **Hand-rolled policy convention** — plain `app/policies/` POROs with a tiny `authorize!` helper, keeping the no-framework character of ADRs 0004/0005.

The choice is genuinely open; scoped queries remain the first line either way (most controllers never need an explicit policy).

## Alternatives

| Alternative | Why not |
|-------------|---------|
| CanCanCan | Single Ability class becomes a god object; rule DSL harder for agents to verify than plain methods. |
| action_policy | Capable, smaller mindshare; if adopting a gem, Pundit's ubiquity is the point. |

## Consequences / Invariant

The settled invariant, independent of mechanism: **an unauthorized action is a failing test.** Every pattern ships request specs proving the wrong user (wrong account, insufficient role, logged out) gets a 404/403/redirect — see the minimum-tests rule in `docs/patterns/bonding_rules.md`. Mechanism can change later; those specs are the durable asset. Until decided: keep using scoped queries + the existing concerns; do not introduce policy objects piecemeal.

**Revisit when:** the first feature needs a per-record or per-role rule that scoped queries can't express — resolve this ADR before building it.
