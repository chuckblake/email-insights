---
title: "ADR 0002: PostgreSQL as the only database"
description: "PostgreSQL everywhere — pgvector, JSONB, ILIKE search, array filters, and the Solid adapters all assume it"
category: decision
status: accepted
applies_to: [database, postgresql, sqlite, pgvector]
last_updated: 2026-07-19
---

# 0002 — PostgreSQL as the only database

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Rails 8 pushes SQLite as a production-viable default. The template needed one database across dev/test/production.

## Decision

PostgreSQL, everywhere. Kernel features assume it: pgvector via `neighbor` (AI embeddings), JSONB columns with the `Datable` accessors, `ILIKE` in `Searchable`, PostgreSQL array-overlap filters in `Filterable` (`:array` type), and SolidQueue/SolidCache/SolidCable running on the same PG instance.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| SQLite | No pgvector, no ILIKE/array-operator parity — the concern trio and AI layer would need rewrites. |
| MySQL | No pgvector; JSONB/array ergonomics weaker; no team familiarity dividend. |

## Consequences / Invariant

Patterns may freely use PG-specific features (JSONB, arrays, trigram, tsvector, pgvector). Never write adapter-portable SQL at the cost of clarity.

**Revisit when:** effectively never for this template line.
