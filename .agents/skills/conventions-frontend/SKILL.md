---
name: conventions-frontend
description: >-
  Load frontend conventions before writing code. Invoke when working with views,
  ERB templates, CSS, Tailwind, admin UI, forms, tables, flash messages, modals,
  dialogs, page titles, layouts, partials, navigation, or any visual component.
  Triggers on: view, template, CSS, tailwind, admin, form, table, flash, modal,
  dialog, slide-over, dropdown, page title, layout, partial, navigation, breadcrumb,
  BEM, component, sidebar, icon, SVG.
---

# Frontend Conventions

Load these conventions before writing views, CSS, or UI components.

## Before Writing Code

**Always re-read these docs now, even if you read them earlier in this session.** Long conversations compress earlier context — "already loaded" is not a substitute for reading the files again.

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/frontend/admin_context_menu.md` | Admin context menus, right-click actions, dropdown patterns |
| `docs/conventions/frontend/admin_ui_patterns.md` | Admin page structure, BEM classes, sidebar, inline SVG icons |
| `docs/conventions/frontend/css_architecture.md` | Tailwind setup, custom CSS layers, design tokens |
| `docs/conventions/frontend/flash_messages.md` | Flash messages, toast notifications, notification_controller |
| `docs/conventions/frontend/forms.md` | Form patterns, validations, error display |
| `docs/conventions/frontend/interactive_overlays.md` | Modals, dialogs, slide-overs, dropdowns |
| `docs/conventions/frontend/layouts_and_views.md` | Layout structure, partials, content_for |
| `docs/conventions/frontend/micro_interactions.md` | Animations, transitions, loading states |
| `docs/conventions/frontend/icons.md` | Icon dispatcher, SVG vs Tabler themes, adding new icons |
| `docs/conventions/frontend/page_titles.md` | content_for(:title), browser tab titles |
| `docs/conventions/frontend/pagination.md` | Kaminari pagination, themes, page_entries_info, Turbo Frame integration |
| `docs/conventions/frontend/selection_and_navigation.md` | Navigation patterns, active states, breadcrumbs |
| `docs/conventions/frontend/tables.md` | Data tables — sorting, pagination, bulk selection |
| `docs/conventions/frontend/tailwind.md` | Tailwind utility conventions, component extraction |

**Read only what's relevant.** Building a form? Read forms.md. Building an admin page? Read admin_ui_patterns.md + layouts_and_views.md.

## After Writing Code — Verify

- [ ] Admin UI uses BEM component classes (not ad-hoc Tailwind soup)
- [ ] Flash messages use the notification_controller pattern
- [ ] Forms follow the standard pattern (error display, labels, help text)
- [ ] Admin icons use inline SVG via IconsHelper (not icon fonts)
- [ ] Page titles set via content_for(:title)
- [ ] Layouts and partials follow the naming/nesting conventions

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/frontend/[files you read]
```
