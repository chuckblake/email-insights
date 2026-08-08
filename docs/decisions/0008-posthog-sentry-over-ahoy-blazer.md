---
title: "ADR 0008: PostHog + Sentry over Ahoy/Blazer"
description: "Hosted product analytics and error tracking — no first-party analytics tables to build and secure"
category: decision
status: accepted
applies_to: [analytics, posthog, sentry, ahoy, blazer, monitoring]
last_updated: 2026-07-19
---

# 0008 — PostHog + Sentry over Ahoy/Blazer

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Generated apps need product analytics and error tracking from day one, without each app growing a bespoke analytics subsystem.

## Decision

**PostHog** (`posthog-ruby` + JS snippet, `PosthogTracking` concern) for product analytics, **Sentry** (`sentry-ruby`/`sentry-rails`) for error tracking, GTM for tag management. See `docs/analytics.md`.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Ahoy + Blazer | First-party data is attractive, but it means events tables to migrate and prune, dashboards to build, and a SQL console (Blazer) to secure — per app. Hosted tools ship working funnels/session-replay/alerting on day one. |
| Plausible/GA4 only | Page analytics without product events or error tracking; solves a different problem. |

## Consequences / Invariant

Patterns emit product events through the existing PostHog layer (`docs/conventions/integrations/analytics_tracking.md`) — never add a parallel events table for analytics. (An *audit* log is a different concern — see the pending audit rule in `docs/patterns/bonding_rules.md`.)

**Revisit when:** data-residency or cost forces self-hosting — PostHog self-hosted is the first stop, not Ahoy.
