---
title: <Pattern name>
domain: <auth|data|jobs|hotwire|ai|admin|ops>
status: active
last_updated: YYYY-MM-DD
sources:
  - docs/<subsystem>/<file>.md
  - app/<path>/<file>.rb
source_hash: <16-char sha256>
---

# <Pattern name>

## What it is

<2–4 sentences. Plain English. The mental model — what concept the pattern names and what problem it solves in this codebase. No class names or function references unless they're load-bearing for understanding.>

## Why it exists

<2–4 sentences. The forcing function. What goes wrong without this pattern? What constraint does it satisfy (multi-tenant data isolation, real-time UI updates, prompt cost, reliability under retry, etc.)?>

## Where it lives

<Bulleted list of repo-relative code paths and `docs/` references. The "if you want to dig" pointers. Keep tight — 3–8 entries. Examples:>

- `app/models/current.rb` — the per-request `Current` attributes object.
- `app/controllers/application_controller.rb#set_current` — where `Current.user` and `Current.account` are populated per request.
- `docs/auth/accounts.md` — Account → User hierarchy and roles.

## How to extend it

<The actionable part. When a developer is adding a new model, controller, job, etc. — what do they do to participate in this pattern correctly? Numbered steps or a short bullet list. Reference relevant `docs/conventions/` rules rather than restating them. Examples:>

1. Add `belongs_to :account` to your new model.
2. Apply `default_scope { where(account: Current.account) }` (or use the `AccountScoped` concern if one exists).
3. See `docs/conventions/data_layer/activerecord_patterns.md` for the full scoping rules.

## Common pitfalls

<2–4 bullets. The mistakes the codebase has actually seen, or the ones a thoughtful developer would predictably make. Link `docs/solutions/` entries when relevant. Examples:>

- Forgetting to scope a model to `Current.account` — leaks data across tenants. Tests that don't span tenants won't catch this; cross-tenant integration coverage is the only signal.
- Calling code that depends on `Current.account` from a background job without setting `Current` first — `Current` is per-request and resets between jobs.
- See [`docs/solutions/<related-entry>.md`](../solutions/<related-entry>.md) for the time this bit us.

## See also

<Cross-links to other `docs/learnings/` patterns this one composes with, and to relevant `docs/` reference material. Examples:>

- [`auth-current-scope.md`](auth-current-scope.md) — how `Current` is populated and reset per request.
- [`data-default-scope.md`](data-default-scope.md) — `default_scope` patterns and gotchas.
- `docs/auth/accounts.md` — Account/User model reference.
