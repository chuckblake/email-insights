---
title: "ADR 0012: Feature flags — Flipper vs hand-rolled Feature model"
description: "OPEN — no flag system exists; Flipper vs a small hand-rolled Feature model when the need arrives"
category: decision
status: open
applies_to: [feature-flags, flipper, rollout]
last_updated: 2026-07-19
---

# 0012 — Feature flags: Flipper vs hand-rolled Feature model

**Status:** open
**Date:** 2026-07-19

## Context

**Current reality:** no flag system. The nearest things are boot-time config switches (`registrations_open`, `app_demo_enabled`) — deploy-time, not runtime, and not per-actor.

Flags and entitlements are different concerns and must not be conflated: **flags = operational rollout** (kill switches, percentage rollout, per-account beta), temporary by design; **entitlements = commercial gating** (what a plan includes), permanent by design — see `docs/patterns/entitlements.md` and ADR 0011.

## Decision

Open. Candidates:

1. **Flipper** (+ `flipper-active_record`, optional UI) — actors, groups, percentages out of the box; well-maintained; adds tables and a dashboard to secure behind `AdminConstraint`.
2. **Hand-rolled `Feature` model** — a `features` table (key, enabled, account_id nullable) with a `Feature.enabled?(key, account: nil)` helper and a small admin CRUD (the admin scaffolding recipe makes this cheap). Covers kill switches and per-account betas; no percentages.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| LaunchDarkly / hosted | Cost and external dependency unjustified at template scale. |
| Environment variables per flag | Deploy-coupled, not per-account, invisible to admins. |

## Consequences / Invariant

Until decided: don't introduce either system speculatively. If a feature needs a temporary switch today, a boot-time config flag is acceptable; note it here so the eventual system absorbs it. Never gate commercial access with a flag (that's the Entitlement seam's job).

**Revisit when:** the first need for a runtime or per-account toggle appears — pick based on whether percentage rollout is actually required (yes → Flipper; no → hand-rolled is a one-day build).
