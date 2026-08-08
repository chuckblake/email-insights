---
title: "ADR 0007: Kaminari over Pagy"
description: "Kaminari pagination with two shipped partial themes (app + admin)"
category: decision
status: accepted
applies_to: [pagination, kaminari, pagy]
last_updated: 2026-07-19
---

# 0007 — Kaminari over Pagy

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Every index page paginates, in two visual contexts (front-end and admin) that must match their design systems.

## Decision

Kaminari, with two shipped themes: `kaminari/app/` (semantic design tokens — `bg-card`, `border-border`) and `kaminari/admin/` (admin Tailwind palette). Usage: `paginate @records, theme: "app"|"admin"` paired with `page_entries_info`, configured in `config/initializers/kaminari_config.rb`. See `docs/conventions/frontend/pagination.md`.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Pagy | Faster and lighter, but its helper-generated markup makes per-context theming awkward — Kaminari's partial-based themes are exactly the customization surface the two-theme design leans on. |
| Hand-rolled | Pagination is a solved problem; don't. |

## Consequences / Invariant

All pagination goes through Kaminari with the correct theme; never hand-build pagination markup or mix in Pagy.

**Revisit when:** pagination shows up in profiles as a real cost (it won't at template-app scale).
