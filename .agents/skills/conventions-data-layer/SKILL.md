---
name: conventions-data-layer
description: >-
  Load data layer conventions before writing code. Invoke when working with
  ActiveRecord models, database migrations, schema changes, queries, scopes,
  associations, caching, JSONB columns, state machines, or data access patterns.
  Triggers on: model, migration, schema, column, index, scope, association,
  cache, jsonb, store_accessor, state machine, status column, enum, query.
---

# Data Layer Conventions

Load these conventions before writing models, migrations, or data access code.

## Before Writing Code

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/data_layer/activerecord_patterns.md` | ActiveRecord idioms, query patterns, associations |
| `docs/conventions/data_layer/caching.md` | Caching strategies, cache keys, invalidation |
| `docs/conventions/data_layer/jsonb_data_accessors.md` | JSONB columns, data accessors, store_accessor |
| `docs/conventions/data_layer/schema_conventions.md` | Schema design, column naming, index conventions |
| `docs/conventions/data_layer/state_records.md` | State machine patterns, status columns, transitions |

**Read only what's relevant.** Writing a migration? Read schema_conventions. Adding a JSONB column? Read jsonb_data_accessors.

## After Writing Code — Verify

- [ ] Migrations follow naming conventions and include indexes where needed
- [ ] JSONB accessors use the project's store_accessor pattern
- [ ] Scopes are chainable and follow naming conventions
- [ ] State transitions are validated and logged
- [ ] Cache keys follow the invalidation pattern
- [ ] No N+1 queries introduced (includes/preload used where needed)

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/data_layer/[files you read]
```
