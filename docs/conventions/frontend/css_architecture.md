# CSS Architecture

> For how the asset pipeline works (Propshaft, importmap, Tailwind build tasks, production precompilation), see [`docs/frontend/asset_pipeline.md`](../../frontend/asset_pipeline.md).

## Maintain two independent Tailwind entrypoints — never cross-import

- `application.css` — public-facing pages (uses `stylesheet_link_tag "tailwind"`)
- `admin.css` — admin panel (uses `stylesheet_link_tag "admin"`)

```erb
<%# GOOD — each layout gets exactly one entrypoint %>
<%# application layout: %> <%= stylesheet_link_tag "tailwind", "data-turbo-track": "reload" %>
<%# admin layout: %>      <%= stylesheet_link_tag "admin", "data-turbo-track": "reload" %>

<%# BAD — admin layout pulling in both %>
<%= stylesheet_link_tag "tailwind", "data-turbo-track": "reload" %>
<%= stylesheet_link_tag "admin", "data-turbo-track": "reload" %>
```

## Place shared components in `shared/` — never duplicate across scopes

If a component appears in both admin and front-end (flash messages, modals, notifications), it belongs in `shared/`.

```css
/* GOOD — shared/flash.css, imported by both entrypoints */
@layer components {
  .flash-message { @apply rounded-lg shadow-lg border p-4 flex items-start gap-3; }
  .flash-message--notice { background-color: var(--toast-success-bg); }
}

/* BAD — duplicating in both scopes */
/* admin/flash.css */  .admin-flash { /* same styles */ }
/* application/flash.css */  .app-flash { /* same styles again */ }
```

## Directory structure

```
app/assets/tailwind/
  application.css              # Public entrypoint
  admin.css                    # Admin entrypoint
  shared/                      # Imported by BOTH entrypoints
    variables.css              # Design tokens (CSS custom properties)
    modals.css, notifications.css, flash.css, lightbox.css, markdown.css, tables.css
  application/                 # Front-end ONLY
    theme.css                  # Brand colors (@theme inline, OKLCH) — CUSTOMIZE PER APP
    base.css, layout.css, header.css, forms.css, cards.css, components.css, animations.css
  admin/                       # Admin ONLY
    layout.css, sidebar.css, header.css, cards.css, tables.css,
    forms.css, buttons.css, badges.css, errors.css, utilities.css
```

## Follow the import order: Tailwind, then shared, then scope-specific

Both entrypoints use this order:

1. `@import "tailwindcss"` — always first
2. Shared partials (`./shared/*`) — tokens and cross-cutting components
3. Scope-specific (`./application/*` or `./admin/*`)

Within each group: tokens/variables first, layout, components, utilities last.

## Use semantic theme tokens in front-end views — Tailwind palette in admin

```css
/* GOOD — application/theme.css defines semantic tokens */
@theme inline {
  --color-primary: oklch(0.52 0.14 155);
  --color-primary-foreground: oklch(0.99 0.005 150);
  --color-accent: oklch(0.65 0.16 35);
}
```

```erb
<%# GOOD — front-end uses semantic tokens %>
<button class="bg-primary text-primary-foreground">Save</button>

<%# BAD — front-end hardcodes Tailwind colors %>
<button class="bg-emerald-600 text-white">Save</button>
```

Admin CSS uses Tailwind's built-in palette directly (`bg-indigo-600`, `text-gray-700`) via `@apply`.

## Use admin BEM naming in `@layer components` — never flat class names

```css
/* GOOD — admin/sidebar.css */
@layer components {
  .admin-sidebar { @apply border-r border-gray-200 bg-white flex flex-col; }
  .admin-sidebar--expanded { @apply w-52; }
  .admin-sidebar__nav-link { @apply flex items-center gap-3 rounded-md px-2.5 py-2 text-sm; }
  .admin-sidebar__nav-link.active { @apply bg-indigo-50 text-indigo-700; }
}

/* BAD — flat names without namespace/scoping */
.sidebar { ... }
.nav-link { ... }
.expanded { ... }
```

## Run two CSS watchers in `Procfile.dev` — one per entrypoint

```
css:       bin/rails tailwindcss:watch
css_admin: bin/rails tailwindcss:watch_admin
```

Both tasks use the `tailwindcss-rails` binary. The admin tasks are defined in `lib/tasks/tailwindcss.rake`.

## Use consistent `--sm`, `--md`, `--lg` size modifiers across all admin components

```css
.admin-button--sm { @apply px-3 py-1.5 text-xs; }
.admin-button--md { @apply px-4 py-2 text-sm; }
.admin-button--lg { @apply px-5 py-3 text-base; }
```

## Place responsive overrides OUTSIDE `@layer components` for proper specificity

Styles inside `@layer components` have lower specificity than bare selectors. If your component defines base styles in `@layer components` and you need responsive breakpoint overrides, the overrides must be outside the layer — otherwise the base styles win regardless of media queries.

```css
/* GOOD — base in layer, responsive overrides outside */
@layer components {
  .app-sidebar {
    @apply fixed top-0 left-0 h-screen flex flex-col;
    width: var(--sidebar-width);
  }
}

/* Outside layer — overrides the layer styles at md breakpoint */
.app-sidebar { display: none; }

@media (min-width: 768px) {
  .app-sidebar {
    display: flex;
    width: var(--sidebar-width-collapsed);
  }
}

@media (min-width: 1024px) {
  .app-sidebar {
    width: var(--sidebar-width);
  }
}
```

```css
/* BAD — responsive overrides inside the layer have same specificity as base */
@layer components {
  .app-sidebar { width: var(--sidebar-width); }

  @media (min-width: 768px) {
    .app-sidebar { width: var(--sidebar-width-collapsed); }
    /* This may not override the base — both are in the same layer */
  }
}
```

**Rule:** `@layer components` for base component definitions. Bare selectors (outside any layer) for responsive overrides and JS-driven state overrides (e.g., `.app-sidebar.app-sidebar--collapsed`).

## Front-end CSS files ship as stubs — fill in per app

Files like `application/forms.css`, `cards.css`, `components.css` contain commented example patterns. This is intentional. Fill them in with app-specific styles.

## Customize `application/theme.css` per app

Update the OKLCH color values to match your brand. Use https://oklch.com for color picking.

## Checklist

- [ ] Two entrypoints: `application.css` and `admin.css` compiled independently
- [ ] Shared components (flash, modals, notifications) in `shared/`
- [ ] No style duplication across scopes
- [ ] Import order: Tailwind, shared, scope-specific
- [ ] Front-end views use semantic tokens (`bg-primary`, `text-foreground`)
- [ ] Admin CSS uses BEM naming in `@layer components`
- [ ] `Procfile.dev` has separate `css` and `css_admin` processes
- [ ] Each layout references exactly one stylesheet entrypoint
- [ ] Size modifiers follow `--sm`/`--md`/`--lg` pattern
- [ ] Responsive/state overrides outside `@layer components`
- [ ] `theme.css` customized with app brand colors
