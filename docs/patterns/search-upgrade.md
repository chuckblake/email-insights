---
title: "Search Upgrade"
description: "SOMEDAY — upgrade path from ILIKE Searchable to trigram, pg_search full-text, and hybrid pgvector search"
category: pattern
status: SOMEDAY
applies_to: [search, pg_search, tsvector, trigram, full-text, pgvector, embeddings]
last_updated: 2026-07-19
---

# Search Upgrade

**SOMEDAY — stub.** The kernel's `Searchable` concern is ILIKE-based, which is correct until a table is large or search is a product feature (not an admin convenience). This doc sketches the upgrade ladder so the move starts oriented. It is not yet an executable recipe — promote to PATTERN when first built for real (extract-from-working-code rule).

**The contract for any rung:** the public API stays `.search(query)` on the model, layered inside `Searchable` — call sites and the controller chain ([filtering-and-sorting.md](filtering-and-sorting.md)) must not change.

## The ladder

**Level 0 — today.** `searchable_by` → ILIKE across columns/associations. Fine to ~10⁵ rows with modest traffic.

**Level 1 — trigram indexes (no gem).** Keep the exact same queries; make them fast:

```ruby
enable_extension "pg_trgm"
add_index :users, :email_address, using: :gin, opclass: :gin_trgm_ops
```

Do this per hot column when admin search gets slow. Zero API or code change — often the whole answer.

**Level 2 — full-text via `pg_search`.** When ranking/stemming/multi-word relevance matters (user-facing search): `gem "pg_search"`, `pg_search_scope` with `tsearch: { prefix: true }`, weighted columns (A/B/C/D), and a stored generated `tsvector` column + GIN index for big tables. Wrap the pg_search scope *inside* `Searchable#search` so the concern decides which engine answers — declaration stays in the model.

**Level 3 — hybrid with pgvector.** The kernel already ships pgvector via `neighbor` (extension enabled in `db/migrate/00000000000010_enable_pgvector.rb`; embeddings demo at `/app_demo` — `app_demo_embeddings`, `Ai::Client` embedding calls). Hybrid = run tsvector search and `nearest_neighbors` semantic search, merge with reciprocal rank fusion. Reach for this only when meaning-based retrieval is a product requirement (semantic doc search, RAG) — see [ai-capability.md](ai-capability.md) for the embedding pipeline side.

## When promoted to PATTERN, this doc must gain

Exact migrations for the stored tsvector column, the `Searchable` integration diff, backfill job (following the job idiom), the RRF merge query, and the minimum test suite (relevance smoke tests, not just "returns rows").

## Related patterns

- [filtering-and-sorting.md](filtering-and-sorting.md) — the API this upgrades beneath
- [ai-capability.md](ai-capability.md) — embeddings/RAG (parallel PR)
- ADR [0002](../decisions/0002-postgresql.md) — PG-specific features are fair game
