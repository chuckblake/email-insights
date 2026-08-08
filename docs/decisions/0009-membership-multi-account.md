---
title: "ADR 0009: Membership multi-account + account switcher"
description: "OPEN — whether to move from 1:1 personal accounts to a Membership join model with an account switcher"
category: decision
status: open
applies_to: [accounts, multi-tenancy, membership, account-switcher]
last_updated: 2026-07-19
---

# 0009 — Membership multi-account + account switcher

**Status:** open
**Date:** 2026-07-19

## Context

**Current reality:** one user, one account. `User belongs_to :account` (a personal account is auto-created at registration — `User#create_default_account`); `Account has_many :users, dependent: :restrict_with_error`. There is no Membership join model, no per-account roles beyond the global `User#role` enum, no account switcher. All tenancy flows through `current_user.account` (`docs/auth/accounts.md`).

**Why the retrofit cost compounds:** every feature built meanwhile adds account-scoped tables, `current_user.account` call sites, session assumptions (which account is "current"?), and admin screens that assume 1:1. Each shipped feature makes the eventual migration — backfilling memberships, threading a `current_account` distinct from the user's own, re-scoping queries — strictly more expensive. This is the classic decision that gets harder every week it stays open.

## Decision

Open. **Recorded lean: adopt Membership** — a `memberships` join table (user_id, account_id, role, unique on the pair), `Current.account` resolved from the session, and an account switcher in the user menu. Not yet decided because no generated app has needed multi-account yet, and the lean should be confirmed against a real product need, not speculation.

## Alternatives

| Alternative | Why not (or: why maybe) |
|-------------|-------------------------|
| Keep 1:1 forever | Simplest; fine for pure B2C. Forecloses team/agency products, which this template explicitly targets. |
| Adopt Membership now, pre-need | Violates the extract-from-working-code instinct — but the compounding retrofit cost is the counter-argument. This tension is exactly why the ADR stays open rather than defaulted. |
| Account-per-team duplication (users re-register per team) | UX dead end; splits identity. |

## Consequences / Invariant

Until decided, every PR must preserve: **account access flows only through `Current` / `current_user.account`** — never cache `account_id` in new session state or denormalize "the user's account" into new tables where an association would do. New account-scoped tables use `account_id` FKs (they survive the migration unchanged). Do not build partial membership machinery ad hoc.

**Revisit when:** the first real app needs two users in one account, or invitations — at that point resolve this ADR (lean says: build Membership), don't work around it.
