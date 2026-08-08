---
title: "ADR 0013: PII encryption scope"
description: "OPEN — which columns get Active Record encryption; keys are provisioned but unused; email vs ILIKE search is the crux"
category: decision
status: open
applies_to: [encryption, pii, security, active-record-encryption, privacy]
last_updated: 2026-07-19
---

# 0013 — PII encryption scope

**Status:** open
**Date:** 2026-07-19

## Context

**Current reality:**

- The generator already provisions Active Record encryption keys (`bin/rails db:encryption:init` output lands in credentials at generation time) — **no column uses `encrypts` today**. The capability is armed but unused.
- `connected_services` stores only `provider` + `uid` (plus a small `data` json) — **no OAuth access/refresh tokens are persisted today**, so the classic first encryption target doesn't exist yet.
- The email question is the crux: `users.email_address` is looked up by admins via the `Searchable` concern, which is `ILIKE`-based. Deterministic encryption would break those partial-match lookups (deterministic ciphertext supports only exact equality), and non-deterministic encryption breaks even exact queries — either way, admin email search dies without a **blind index** (e.g. a separate hashed column for exact lookup) plus giving up partial matching.

## Decision

Open on scope (retro-encrypting `email_address` and how far to go). **One rule is settled now:**

> **Columns holding secrets or sensitive PII use Rails `encrypts` from their first migration.** OAuth tokens, API keys we store for users, government IDs, health data — encrypted on day one, never "added later."

## Alternatives

| Alternative | Why not (or: why maybe) |
|-------------|-------------------------|
| Encrypt everything including email now | Breaks the admin's ILIKE Searchable lookups; needs a blind-index design first; no compliance driver yet. |
| Never encrypt email | Fine until a compliance regime (SOC 2 scope, GDPR posture, enterprise DPAs) says otherwise. |
| attr_encrypted / lockbox gems | Rails' built-in `encrypts` exists and keys are already provisioned; no reason for a third-party layer. |

## Consequences / Invariant

Every pattern that adds a column must ask: *is this a secret or sensitive PII?* If yes → `encrypts` in the same migration (deterministic only if the column needs exact-match queries, and never on columns wired into `Searchable`). If a future pattern persists OAuth tokens on `connected_services`, they are encrypted from that migration.

**Revisit when:** a compliance requirement lands, or the first secret-bearing column is proposed — decide the email/blind-index question then.
