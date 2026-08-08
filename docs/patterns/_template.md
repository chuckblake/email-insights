---
title: "<Feature Name>"
description: "<One line: what this pattern builds and when to reach for it>"
category: pattern
status: PATTERN   # KERNEL | PATTERN | GENERATOR | SKIP | SOMEDAY
applies_to: [<keywords, an, agent, would, search, for>]
last_updated: YYYY-MM-DD
---

# <Feature Name>

One-paragraph summary: what gets built, what the app can do afterward.

## When to use / when not to

- **Use when:** <the concrete need this solves>
- **Don't use when:** <the cheaper alternative that usually suffices, with a pointer>
- **Related decision:** <link any `docs/decisions/` ADR this touches — especially open ones>

## Data model

Migration sketch — exact enough to paste and adjust. Follow `docs/conventions/data_layer/schema_conventions.md` (NOT NULL + defaults where possible, real FKs, reversible, two-step NOT NULL on populated tables).

```ruby
create_table :things do |t|
  t.references :account, null: false, foreign_key: true
  t.references :created_by_user, null: false, foreign_key: { to_table: :users }
  t.string :name, null: false
  t.integer :status, null: false, default: 0   # integer-backed Rails enum
  t.timestamps
end
add_index :things, [:account_id, :status]
```

- **Enums:** `enum :status, { draft: 0, active: 1 }` — list values and the badge variant each maps to (`admin_badge` / `BADGE_VARIANTS` in `app/helpers/admin/components_helper.rb`).
- **Indexes:** every FK, plus the composite indexes the index page's filters/sorts need.

## Dependencies

- **Gems:** exact names (+ version constraints only when a floor matters). State which are already in the kernel Gemfile vs. new.
- **Kernel features assumed:** e.g. Account tenancy, `Filterable`/`Sortable`/`Searchable`, SolidQueue, Active Storage, `Ai::Client`.

## Bonding

How the feature attaches to the kernel — see [bonding_rules.md](bonding_rules.md) for the full contract.

- **Tenancy:** how records trace to an account; which queries are account-scoped.
- **Authorization:** who can do what; the request specs that prove an unauthorized action fails.
- **Audit events:** which actions will emit events once the audit-log pattern lands (adopted, pending).
- **Jobs:** side effects enqueued, each following the job idiom (ids, re-find in scope, idempotent, tagged logs).
- **UI slots registered:** index (table + filters + empty state via the concern trio and shared partials), show, `_form`, nav entry.

## Steps

Ordered checklist an agent can execute top to bottom. Each step names the exact file(s) touched.

1. Migration(s) — `db/migrate/...`
2. Model(s) with validations, enums, concerns — `app/models/...`
3. Service object(s) for non-CRUD verbs — `app/services/...`
4. Job(s) — `app/jobs/...`
5. Controller(s) + routes — `app/controllers/...`, `config/routes.rb`
6. Views: index / show / `_form` / filters partial — `app/views/...`
7. Nav entry — sidebar or app navigation
8. Seeds / fixtures
9. Tests (below)
10. Update this pattern doc with anything the build taught you (same PR)

## Tests

Minimum suite — more is fine, less is a bonding violation:

- Model spec: validations + any state transitions
- Request spec: happy path per action **and** the unauthorized case (wrong account / not logged in)
- One happy-path system spec through the primary flow
- Job spec for each job (happy path + one failure mode)

## Gotchas

Numbered list of the mistakes this recipe exists to prevent. Every gotcha earned in a real build gets appended here (compounding rule).

## Related patterns

- <links to sibling pattern docs, conventions docs, and system docs>
