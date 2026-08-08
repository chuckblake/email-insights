---
title: "Filtering & Sorting"
description: "SKIP — covered by the kernel's Filterable/Sortable/Searchable/Datable concerns; no competing filter idiom allowed"
category: pattern
status: SKIP
applies_to: [filtering, sorting, searching, index-pages, concerns, ransack]
last_updated: 2026-07-19
---

# Filtering & Sorting

**SKIP — already covered by the kernel.** Index-page querying is solved by the concern trio; this doc exists to stop anyone (human or agent) from building it again.

## What the kernel provides

| Concern | Path | Gives you |
|---------|------|-----------|
| `Filterable` | `app/models/concerns/filterable.rb` | `filterable_by role: :enum, created_at: :date_range, ...` → `.filter_by(params)`; types: `:enum`, `:boolean`, `:array`, `:date_range`, `:scope` |
| `Sortable` | `app/models/concerns/sortable.rb` | `sortable_by :name, assoc_col: { join:, column: }, x: :scope, default: {...}` → `.sorted_by(params)` + `sort_state` |
| `Searchable` | `app/models/concerns/searchable.rb` | `searchable_by :email_address, account: :name` → `.search(query)` (ILIKE across columns/associations) |
| `Datable` | `app/models/concerns/datable.rb` | JSONB accessors (`data_column`, `json_data_accessors`) — the data layer index pages often display |

The canonical controller chain:

```ruby
@users = User.search(params[:search])
             .filter_by(params)
             .sorted_by(params)
             .page(params[:page]).per(20)
```

UI comes from `Admin::FilterHelper` (`admin_filter_checkboxes` / `_select` / `_toggle` / `admin_active_filters`, all auto-submitting) inside a `_filters.html.erb` partial, composed by the `admin/shared/_resource_index` layout with `_table_header` / `_table_row` / `_table_empty_state`. The admin `users` and `accounts` resources are the canonical live usage — copy them.

Full rules: `docs/conventions/data_layer/filtering.md`, `sorting.md`, `searching.md`; UI in `docs/conventions/frontend/admin_ui_patterns.md` and `tables.md`.

## The rule

**Future patterns must not introduce a competing filter idiom.** Specifically banned:

- Filter/Query *objects* (`UserFilter`, `FilterForm`, query-object layers) duplicating what `filterable_by` declares.
- Ransack or similar param-DSL gems.
- Inline `where` chains built from params in controllers.
- Per-feature bespoke search implementations (that's [search-upgrade.md](search-upgrade.md)'s job, layered *inside* `Searchable`).

A filter need the concern can't express goes through the `:scope` type (`filter_by_{column}` model scope) — that's the extension point. If the trio itself needs a new capability, extend the concern for everyone and update the conventions doc in the same PR.

## Related patterns

- [search-upgrade.md](search-upgrade.md) — upgrading the search backend without changing this API
- [csv-import-export.md](csv-import-export.md) — exports honor the active filter params
- [modals-and-slideouts.md](modals-and-slideouts.md) — bulk actions on filtered tables
