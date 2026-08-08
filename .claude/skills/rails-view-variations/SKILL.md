---
name: rails-view-variations
description: Create and review Rails view variants for design iteration (v1/v2/etc) using ActionView variants and optional ActionVersionPreview tooling.
---

# Rails View Variations

Use this skill when creating multiple UI variants for a single view.

## Preflight

Check which mechanism exists in this repo:

1. Variant templates (`.html+v1.erb`) work with Rails variants.
2. Optional helper tooling (for example `variant_switcher`) may or may not be installed.

If tooling is missing, proceed with plain variant templates and URL/query-driven preview.

## Naming Convention

```text
app/views/{controller}/{action}.html.erb
app/views/{controller}/{action}.html+v1.erb
app/views/{controller}/{action}.html+v2.erb
```

Partials can also be variantized:

```text
app/views/shared/_header.html.erb
app/views/shared/_header.html+v2.erb
```

## Workflow

1. Duplicate baseline view into `+v1`, `+v2`, etc.
2. Make each variant intentionally different (layout, hierarchy, component composition).
3. Verify each variant via the app’s configured variant selection method.
4. Keep controllers unchanged unless the app explicitly requires custom routing/selection.
