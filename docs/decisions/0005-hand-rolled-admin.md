---
title: "ADR 0005: Hand-rolled admin over Administrate/Avo"
description: "Plain-Rails admin with admin-resource scaffolding — no admin framework, for maintenance and importmap reasons"
category: decision
status: accepted
applies_to: [admin, administrate, avo, activeadmin, scaffolding]
last_updated: 2026-07-19
---

# 0005 — Hand-rolled admin over Administrate/Avo

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Every generated app ships an admin panel: user/account management, filters, bulk actions, dashboards.

## Decision

A hand-rolled admin namespace plus admin-resource scaffolding conventions: `AdminConstraint` route guard, `admin/shared/_resource_index` layout with the `Filterable`/`Sortable`/`Searchable` concern trio, `Admin::FilterHelper`, BEM `admin.css` Tailwind entrypoint, collapsible sidebar, slideout panels for bulk ops. Adding an admin resource is a mechanical recipe (`docs/conventions/frontend/admin_ui_patterns.md`), not a framework DSL.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Administrate | Dashboard classes + engine views to override for anything nontrivial; chases Rails releases; its field-type abstraction is a worse language than plain ERB for agents. |
| Avo | Brings its own asset pipeline/build — directly conflicts with ADR 0003 (importmap, no bundler); licensing for the useful tier; heavy DSL. |
| ActiveAdmin | Arbre/Formtastic stack is its own maintenance treadmill. |

**The maintenance argument:** admin gems are frameworks-within-the-framework. Every Rails upgrade waits on their release cycle, every custom screen fights their abstraction, and each brings its own asset story. Plain Rails controllers + shared partials cost more up front (already paid — it's in the kernel) and nothing after.

## Consequences / Invariant

New admin resources follow the scaffolding recipe and shared partials. Never introduce an admin framework beside the hand-rolled panel.

**Revisit when:** the scaffolding recipe stops fitting on one page — fix the recipe, not the decision.
