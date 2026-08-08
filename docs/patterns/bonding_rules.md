---
title: "Bonding Rules"
description: "The contract every pattern must satisfy to attach cleanly to the kernel — active rules, pending rules, and open questions"
category: pattern
applies_to: [patterns, bonding, contract, tenancy, jobs, migrations, tests, ui]
last_updated: 2026-07-19
---

# Bonding Rules

The contract between a pattern and the kernel. A feature that follows its pattern doc but violates these rules is not done. Rules come in three grades:

- **ACTIVE** — the kernel satisfies this today; every pattern must comply now.
- **ADOPTED, PENDING** — we've committed to the rule, but the kernel machinery doesn't exist yet. Don't fake compliance; don't build a one-off substitute.
- **OPEN** — genuinely undecided. An ADR in `docs/decisions/` records the question and the invariant to preserve meanwhile.

## ACTIVE rules

### Jobs

The full idiom lives in [background-jobs.md](background-jobs.md) (with `docs/conventions/integrations/solid_queue_patterns.md` for SolidQueue specifics). The bonding minimum:

1. **Jobs take ids, not objects.** `MyJob.perform_later(record.id)` — never serialize AR objects into arguments.
2. **Re-find records within the appropriate scope.** Look the record up fresh inside `perform`, through its account/owner scope where one exists — never trust a stale or unscoped handle.
3. **Jobs are idempotent.** Running twice must not double-send, double-charge, or double-insert. Guard with state checks, unique keys, or `limits_concurrency`.
4. **Jobs tag their logs.** Prefix log lines with the job class (`Rails.logger.info "[CsvImportJob] ..."`), so failures are attributable in production logs.

### Migrations & schema

1. **NOT NULL + defaults where possible.** New columns on populated tables use the two-step migration in `docs/conventions/data_layer/schema_conventions.md`.
2. **Real foreign keys.** Every reference column gets `foreign_key: true` (or `foreign_key: { to_table: ... }`).
3. **Integer-backed Rails enums** (`t.integer :status, null: false, default: 0` + `enum :status, { ... }`), and every enum value maps to a badge variant (`admin_badge` / `BADGE_VARIANTS` in `app/helpers/admin/components_helper.rb`) so index pages render state consistently.
4. **User-created objects carry a creator reference.** Follow the kernel precedent on `invite_codes`: `t.references :created_by_user, null: false, foreign_key: { to_table: :users }`.

### Tenancy

The kernel today is **one user per account** — a personal account is auto-created at registration (`User#create_default_account`). Multi-account Membership is an OPEN decision ([ADR 0009](../decisions/0009-membership-multi-account.md)); do not build membership machinery ad hoc.

1. Every user-facing record traces to an account — directly via `account_id` or through an owning association (Task → Project → Account).
2. Reach the account only through `Current` / `current_user.account`; scoped queries are the authorization boundary (`docs/conventions/domain/authorization_patterns.md`). Concentrating access this way keeps the eventual Membership retrofit contained.

### Verbs beyond CRUD are service objects

Publish, import, close, invite — anything that isn't a plain create/read/update/destroy is a service object (`app/services/`), and the service is what enqueues its side-effect jobs. Controllers stay thin; jobs are enqueued from one place.

### UI slots

Every new user-facing object registers the standard slots:

1. **Index** — table with filters and empty state, built on the existing `Filterable` / `Sortable` / `Searchable` concerns and the shared partials (`admin/shared/_resource_index`, `_table_header`, `_table_row`, `_table_empty_state`; app-side equivalents in `app/views/shared/`). See [filtering-and-sorting.md](filtering-and-sorting.md) — competing filter idioms are banned.
2. **Show** page.
3. **`_form` partial** shared by new/edit.
4. **Nav entry** — admin sidebar (`admin/shared/_sidebar`) or app navigation, whichever surface owns the feature.

### Minimum tests per pattern

- Model spec covering validations (and state transitions if any).
- Request spec per controller: happy path **and** the unauthorized case — see the invariant under OPEN below.
- One happy-path system spec through the primary flow.

### Docs stay true

The pattern doc is updated **in the same PR** as the feature it describes — same bar as the `CLAUDE.md` critical rules for `docs/`, `/support`, and `docs/solutions/`. Built something a pattern covers? Correct the recipe. Built something new? Write the pattern (see the compounding rule in [README.md](README.md)).

## ADOPTED, PENDING rules

- **Audit events.** Rule: user-significant actions emit an audit event. **Pending the audit-log pattern** — there is no Activity/AuditEvent model in the kernel today. Until that pattern lands, do *not* hand-roll per-feature audit tables; instead list the events your feature *will* emit in its pattern doc's Bonding section so the backfill is mechanical.

## OPEN questions (check before you bond)

- **Multi-account membership** — [ADR 0009](../decisions/0009-membership-multi-account.md). Invariant: account access flows through `Current` / `current_user.account`.
- **Authorization mechanism** (Pundit vs hand-rolled policies) — [ADR 0010](../decisions/0010-authorization-mechanism.md). The settled invariant either way: **an unauthorized action is a failing test.** Every pattern's request specs must prove the wrong user gets a 404/403/redirect — the enforcement mechanism may change; the test obligation will not.
