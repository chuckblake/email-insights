---
title: "ADR 0006: Solid trifecta over Redis/Sidekiq"
description: "SolidQueue + SolidCache + SolidCable on PostgreSQL — one datastore, no Redis"
category: decision
status: accepted
applies_to: [background-jobs, solid-queue, sidekiq, redis, cache, action-cable]
last_updated: 2026-07-19
---

# 0006 — Solid trifecta over Redis/Sidekiq

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Jobs, cache, and Action Cable each traditionally demanded Redis — a second datastore to provision, monitor, and secure for every deployed app.

## Decision

The Rails 8 Solid trifecta on PostgreSQL: **SolidQueue** (queues in `config/queue.yml`, cron in `config/recurring.yml`, Mission Control — Jobs at `/jobs`), **SolidCache**, **SolidCable**. One datastore for everything; jobs are rows you can inspect with SQL; `limits_concurrency` covers dedup/rate limiting. See `docs/jobs.md` and `docs/conventions/integrations/solid_queue_patterns.md`.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Sidekiq + Redis | Higher raw throughput, but adds Redis to every deploy; Pro features are paid; template apps are nowhere near PG-queue limits. |
| GoodJob | Also PG-backed and solid, but Solid* is the Rails-default direction with first-party maintenance. |
| Resque / DelayedJob | Legacy. |

## Consequences / Invariant

Patterns write Active Job classes (idiom in `docs/patterns/background-jobs.md`) and never assume Redis exists. No pattern may add a Redis dependency.

**Revisit when:** sustained queue throughput measurably saturates PostgreSQL — a scale problem to celebrate, then solve per-app.
