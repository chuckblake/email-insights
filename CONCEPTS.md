# CONCEPTS.md — Domain Vocabulary

Shared domain vocabulary for email_insights: entities, named processes, and status
concepts with project-specific meaning. Read this when orienting to the codebase
or discussing domain concepts; it accretes alongside `docs/solutions/` (the
`ce-compound` skill adds entries when new vocabulary solidifies).

**Rules:** glossary only — one term, one tight definition, a pointer to the code
that owns it. No how-tos (→ `docs/`), no conventions (→ `docs/conventions/`),
no war stories (→ `docs/solutions/`).

## Entities

- **Account** — the tenant. Owns users, payments, and the subscription. (`app/models/account.rb`)
- **User** — the actor. Belongs to an account; authenticates via password, magic link, or OAuth. (`app/models/user.rb`)
- **Session** — a database-backed login (cookie references the row; revocable server-side). (`app/models/session.rb`)

## Processes

_Add named processes as they emerge (e.g. "Checkout", "Onboarding") — the name the team actually says out loud, defined once._

## Status concepts

_Add status vocabulary with non-obvious semantics (e.g. what "pending" vs "completed" implies about side effects)._
