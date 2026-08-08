---
title: "Schema Change Checklist"
description: "Step-by-step checklist for database schema changes — migrations, model updates, fixtures, testing"
category: workflow
applies_to: [migration, schema, database, column, index, table, alter]
last_updated: 2026-04-01
---

# Schema Change Checklist

Systematic checklist for any database schema change. Follow this when adding columns, creating tables, modifying types, adding indexes, or altering constraints.

## Pre-Implementation Planning

- [ ] **Review impact** — which models, controllers, views, and services reference this table?
- [ ] **Check dependencies** — do other migrations or features depend on the current schema?
- [ ] **Consider rollback** — can this migration be reversed cleanly? What happens if you need to revert in production?
- [ ] **Timing** — will this migration lock tables? For large tables, consider `disable_ddl_transaction!` or batched approaches.

## Migration Checklist

### Structure

- [ ] Migration is **reversible** (`change` method, or explicit `up`/`down`)
- [ ] Column type is correct (e.g., `bigint` for foreign keys, `text` vs `string`, `decimal` for money)
- [ ] Default values are set where appropriate (`default: false`, not nullable booleans)
- [ ] Null constraints are explicit (`null: false` where the column must always have a value)
- [ ] Foreign keys use `references` with `foreign_key: true`

### Indexes

- [ ] Foreign key columns are indexed
- [ ] Columns used in `WHERE`, `ORDER BY`, or `GROUP BY` have appropriate indexes
- [ ] Unique constraints use unique indexes (not just model validations)
- [ ] Composite indexes have columns in the correct order (most selective first)
- [ ] No duplicate indexes (check existing indexes before adding)

### Naming

- [ ] Column names follow Rails conventions (`_id` suffix for FKs, `_at` for timestamps, `_count` for counters)
- [ ] Boolean columns use `is_` or question-style names where unclear (e.g., `archived`, `published`)
- [ ] Migration file has a descriptive name (`add_status_to_payments`, not `update_payments`)

## Model Updates

After the migration, update the model:

- [ ] **Validations** — add presence, format, inclusion, or custom validations for new columns
- [ ] **Associations** — add `belongs_to`, `has_many`, etc. if adding foreign keys
- [ ] **Scopes** — add or update scopes that should include the new column
- [ ] **Accessors** — update any custom getters/setters or computed attributes
- [ ] **Concerns** — check if any included concerns need updates
- [ ] **Callbacks** — do any `before_save` or `after_create` callbacks need to set the new column?
- [ ] **Serialization** — update `as_json`, API serializers, or Turbo Stream broadcasts if they should include the new data

## Fixture Updates

**Every fixture file referencing the changed table must be updated.** Incomplete fixtures cause confusing test failures.

- [ ] All fixture records include the new column (with realistic values, not just `nil`)
- [ ] Fixture values satisfy any new validations or constraints
- [ ] Association fixtures are consistent (if adding a FK, the referenced record exists)
- [ ] Check for fixtures in `spec/fixtures/` — these are the canonical test data

## Test Checklist

- [ ] **Migration test** — `rails db:migrate` and `rails db:rollback` both work
- [ ] **Null safety** — test behavior when the new column is `nil` (if nullable)
- [ ] **Edge cases** — empty strings, boundary values, very long strings
- [ ] **View rendering** — pages that display data from this table still render
- [ ] **Form submission** — forms that write to this table include the new field and pass strong params
- [ ] **Existing specs** — run the full suite, not just new specs
- [ ] **Scope behavior** — scopes that filter on the table still return expected results

## Code Review Checklist

Before merging:

- [ ] Migration is reversible
- [ ] All fixtures updated
- [ ] Model validations match DB constraints (e.g., `null: false` has `validates :x, presence: true`)
- [ ] No N+1 queries introduced (check `includes` / `preload` on affected queries)
- [ ] Strong parameters updated for new columns
- [ ] Admin views updated if the admin panel displays this data
- [ ] Seed data updated if relevant

## Common Gotchas

### Deferred column reads

If you add a column and read it in the same deployment, ActiveRecord may not see the new column because it caches the schema. In zero-downtime deployments:

1. Deploy the migration first
2. Deploy the code that reads the column second

Or use `reset_column_information` in migrations that seed data.

### Incomplete fixtures

The #1 cause of mysterious test failures after schema changes. Symptoms:
- Tests that were passing now fail with `NOT NULL violation`
- Fixtures load but associations are broken
- Tests pass individually but fail when run together

**Fix**: grep all fixture files for the table name and update every one.

### Boolean columns without defaults

```ruby
# Bad — existing rows get NULL, which is neither true nor false
add_column :users, :verified, :boolean

# Good — explicit default, backfill existing rows
add_column :users, :verified, :boolean, default: false, null: false
```

### Premature version checks

Don't check `column_exists?` or `ActiveRecord::Base.connection` in model files to handle migration timing. Instead, keep code and migration deployment coordinated.
