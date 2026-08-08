# Tailwind Conventions


## Extract repeated patterns into BEM `@layer components` classes

When a Tailwind class string appears 3+ times or is 5+ utilities with semantic meaning, extract it.

```erb
<%# GOOD — semantic BEM class %>
<div class="admin-card p-6">
  <h3 class="admin-card__title">Account Details</h3>
</div>

<%# BAD — Tailwind soup %>
<div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
  <h3 class="text-lg font-semibold text-gray-900 mb-4">Account Details</h3>
</div>
```

## Keep one-off spacing and layout tweaks as inline Tailwind

Do not extract classes used only once.

```erb
<%# GOOD — one-off layout stays inline %>
<div class="mt-6 flex gap-4">
  <%= admin_button_to "Save", save_path %>
</div>
```

```css
/* BAD — unnecessary extraction for a one-off */
.save-cancel-row { @apply mt-6 flex gap-4; }
```

### Decision table: extract vs. inline

| Situation | Action |
|-----------|--------|
| Pattern appears 3+ times | Extract to `@layer components` |
| 5+ utilities with semantic meaning ("this is a card") | Extract |
| Structural component (layout, table, form group) | Extract |
| One-off spacing/positioning (`mt-4`, `flex gap-4`) | Keep inline |
| Single responsive modifier on unique element | Keep inline |
| Color/size used in one place only | Keep inline |

## Use BEM naming: `.{namespace}-{block}__{element}--{modifier}`

```css
@layer components {
  /* Base — structural styles every instance needs */
  .admin-badge { @apply inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium; }

  /* Modifiers — variants */
  .admin-badge--green { @apply bg-green-100 text-green-800; }
  .admin-badge--red { @apply bg-red-100 text-red-800; }
}
```

```css
/* BAD — outside @layer, flat names, mixed concerns */
.badge { display: inline-flex; border-radius: 9999px; }
.some-unrelated-thing { @apply mt-4; }
```

## Order component CSS files: base, then elements, then modifiers

```css
@layer components {
  .admin-button { @apply ...; }           /* base */
  .admin-button__icon { @apply ...; }     /* element */
  .admin-button--primary { @apply ...; }  /* modifier */
  .admin-button--sm { @apply px-3 py-1.5 text-xs; }  /* size modifier */
}
```

## Use CSS custom properties for themeable values — `@apply` for universal utilities

```css
/* GOOD — structural via @apply, themeable via var() */
.modal-backdrop {
  @apply absolute inset-0 transition-opacity;
  background-color: var(--overlay-bg);
}

/* BAD — hardcoded colors that may need theming */
.toast--success { @apply bg-green-50 border-green-200 text-green-800; }
```

Design tokens live in `shared/variables.css`:

```css
:root {
  --overlay-bg: rgb(0 0 0 / 0.6);
  --transition-fast: 150ms;
  --toast-success-bg: oklch(0.962 0.044 156.7);
}
```

**Rule:** If a value might change between themes or contexts, make it a token.

## Use `focus:ring-2` — not `focus-visible:ring-2`

Show focus rings on all focus events (including mouse clicks). Simpler and more accessible.

```css
/* GOOD */
.admin-button { @apply focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2; }

/* BAD — keyboard-only focus */
.admin-button { @apply focus-visible:ring-2 focus-visible:ring-indigo-500; }
```

## Write styles mobile-first — add breakpoints for larger screens

```erb
<%# GOOD — mobile-first %>
<div class="grid grid-cols-1 md:grid-cols-3 gap-6">

<%# BAD — desktop-first with mobile overrides %>
<div class="grid grid-cols-3 gap-6 sm:grid-cols-1">
```

## Add `sr-only` text to icon-only buttons and `aria-label` to landmarks

```erb
<%# GOOD %>
<button class="admin-icon-button" title="Delete">
  <%= admin_icon(:delete, size: "w-4 h-4") %>
  <span class="sr-only">Delete</span>
</button>

<aside class="admin-sidebar">
  <nav aria-label="Admin navigation">...</nav>
</aside>

<%# BAD — div soup with no landmarks or screen reader text %>
<div class="sidebar"><div class="nav">...</div></div>
```

## Never use arbitrary bracket values — use CSS custom properties instead

```css
/* GOOD */
:root { --sidebar-width-expanded: 13rem; }
.admin-sidebar--expanded { width: var(--sidebar-width-expanded); }
```

```erb
<%# BAD %>
<aside class="w-[208px]">
```

## Semantic color system

| Color | Meaning |
|-------|---------|
| **Indigo** | Primary actions, selected states, focus rings |
| **Green** | Success, active, completed |
| **Blue** | Processing, info |
| **Red/Rose** | Errors, destructive actions |
| **Yellow** | Warnings, pending |
| **Purple** | Admin/special roles |
| **Gray** | Neutral, inactive, disabled |

## Checklist

- [ ] Repeated patterns (3+ uses or 5+ utilities) extracted to `@layer components`
- [ ] BEM naming with `admin-` namespace for admin components
- [ ] Component CSS ordered: base, elements, modifiers
- [ ] Themeable values use CSS custom properties in `shared/variables.css`
- [ ] Focus states use `focus:ring-2` (not `focus-visible`)
- [ ] Responsive styles are mobile-first
- [ ] Icon-only buttons have `sr-only` text
- [ ] Navigation landmarks use `aria-label`
- [ ] No arbitrary bracket values (`w-[347px]`, `text-[#1a2b3c]`)
- [ ] One-off tweaks stay as inline Tailwind (not extracted)
