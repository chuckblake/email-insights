---
title: "ADR 0004: Custom auth over Devise"
description: "Hand-rolled bcrypt + sessions-table auth with magic links, OmniAuth, and impersonation — no auth engine"
category: decision
status: accepted
applies_to: [authentication, devise, sessions, magic-links, omniauth]
last_updated: 2026-07-19
---

# 0004 — Custom auth over Devise

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Every generated app needs auth with: password sign-in, magic links, Google/LinkedIn OAuth, revocable server-side sessions, admin impersonation, and anonymous admin browsing.

## Decision

Custom auth in the Rails 8 style: bcrypt `has_secure_password`, a `sessions` table (cookie references the row — revocable server-side), magic links, OmniAuth (`omniauth-google-oauth2`, `omniauth-linkedin-openid`), impersonation via `Current.true_user`, and `connected_services` for OAuth identities. See `docs/auth/overview.md`.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Devise | Engine views/controllers to override for every customization; its module DSL fights the custom session model, impersonation, and magic-link flows; upgrades track Devise's release cadence, not ours. |
| Rails 8 auth generator | The right idea (it inspired this design) but a subset — no OAuth, magic links, or impersonation. |

## Consequences / Invariant

Auth code is plain app code any agent can read and extend. Patterns extend the existing flows (`Authentication` concern, `Current`, `sessions`) — never bolt on an auth engine beside them.

**Revisit when:** a compliance need (SSO/SAML, WebAuthn) exceeds what the hand-rolled layer should absorb — evaluate a focused library for that piece only.
