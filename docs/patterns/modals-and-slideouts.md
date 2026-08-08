---
title: "Modals & Slideouts"
description: "Usage recipe for the kernel's existing overlay machinery — modal, panel, and slideout controllers with shared partials"
category: pattern
status: KERNEL
applies_to: [modal, slideout, panel, overlay, dialog, stimulus, turbo-frame]
last_updated: 2026-07-19
---

# Modals & Slideouts

**KERNEL — the machinery exists. This is a usage recipe. Never build a second overlay system.** If a need isn't covered, extend these controllers; do not add a new modal library, a `<dialog>`-based sibling, or a per-feature popup implementation.

## The machinery

| Piece | Path | Job |
|-------|------|-----|
| Modal controller | `app/javascript/controllers/modal_controller.js` | Show/hide dialogs; inline or lazy backend content via Turbo Frame `src-param`; auto-open; remove-on-close; auto-closes on `turbo:submit-end` success; Escape/backdrop/X dismiss |
| Slideout controller | `app/javascript/controllers/slideout_panel_controller.js` | Right-edge panel for bulk ops, edit forms, detail views; loads via `slideout_panel_frame` Turbo Frame; `closeOnSuccess` |
| Panel controller | `app/javascript/controllers/panel_controller.js` | Persistent floating panel (e.g. debug panel) with localStorage + URL-param activation |
| Modal partial | `app/views/shared/_modal.html.erb` | Canonical modal markup — backdrop, panel, close button; locals: `id:`, `auto_open:`, `remove_on_close:` |
| Slideout partial | `app/views/admin/shared/_slideout_panel.html.erb` | Canonical slideout markup with the `slideout_panel_frame` Turbo Frame |
| App-wide mount | `app/views/layouts/application.html.erb` → `<div id="modal"></div>` | Target for Turbo Stream-rendered modals appended from anywhere |

Convention layer (correct usage rules, dismiss requirements, `src-param` idiom): `docs/conventions/frontend/interactive_overlays.md`. Which overlay for which interaction: modal = confirmations/forms/detail; slideout = bulk operations/admin edit; dropdown = row menus.

## Live references

With `--app-demo`, working showcase pages exist — read them before wiring your first overlay:

- `/app_demo/modals` — `app/views/app_demo/modals/` (`index`, `_basic_modal`, `_form_modal`, `_backend_modal`, Turbo Stream update)
- `/app_demo/panels` — `app/views/app_demo/panels/` (slideout with `user_panel` frame content)
- `/app_demo/ui/user_modal` — backend-rendered modal content for the `src-param` flow
- `/app_demo/reveals` — lazy Turbo Frame reveals (the non-overlay sibling)

## Recipes

**1. Inline confirmation modal:**

```erb
<div data-controller="modal">
  <button data-action="modal#open" class="...">Delete</button>
  <%= render "shared/modal", id: "confirm_delete" do %>
    <h2 class="text-lg font-semibold mb-4">Delete this record?</h2>
    <%= button_to "Delete", record_path(record), method: :delete, class: "..." %>
  <% end %>
</div>
```

**2. One modal, many records (lazy backend content):** put `data-modal-src-param="<%= path %>"` on each trigger and a `turbo_frame_tag "modal_content"` (with skeleton placeholder) inside the modal panel; the backend action renders a matching `turbo_frame_tag "modal_content"`. The controller resets the frame on close — stale-content-on-reopen is already handled.

**3. Form in a modal:** render the form inside the modal; the controller closes automatically on successful `turbo:submit-end`. Failed validation re-renders inside the frame with the modal still open. Nothing to wire.

**4. Server-pushed modal (Turbo Stream):** render `shared/_modal` with `auto_open: true, remove_on_close: true` into a stream update targeting the app-wide `#modal` div — it opens on arrival and removes itself from the DOM on close.

**5. Admin slideout (bulk ops / row detail):** wrap the table region in `data-controller="slideout-panel"`, render `admin/shared/_slideout_panel`, then open it one of three ways — bulk-action `<select data-action="change->slideout-panel#open">`, `openWithSrc` + `data-slideout-panel-src-param`, or a plain link with `data-turbo-frame="slideout_panel_frame"`. Forms inside close via `data: { action: "turbo:submit-end->slideout-panel#closeOnSuccess" }`.

## Bonding

- Overlay content is normal controller-rendered ERB — the same scoped-query authorization applies to `src` endpoints as to full pages (a modal endpoint leaking cross-account data is still a leak; request-spec it).
- Trigger and targets must live in the same `data-controller` scope (see the conventions doc).
- All three dismiss methods (X, backdrop, Escape) come free from the partials — keep them; don't strip the close button for "design reasons."

## Tests

- Request spec for each backend-rendered frame endpoint (content + unauthorized case).
- System spec: open the overlay, perform the primary action, assert it closed and the page updated. (Cuprite runs JS — overlay flows are testable; the app_demo specs under `spec/` show the shape.)

## Gotchas

1. A Turbo Frame endpoint that renders a full layout breaks the frame silently — render the frame tag or use `layout: false` semantics per the conventions doc.
2. If a modal reopens showing old content, you bypassed the shared partial/controller reset — use them.
3. Don't nest a modal inside a slideout; pick the right overlay type instead.

## Related patterns

- `docs/conventions/frontend/interactive_overlays.md` — the rules layer for this machinery
- [filtering-and-sorting.md](filtering-and-sorting.md) — slideout bulk actions pair with the table/selection idiom
- `docs/conventions/hotwire/` — Turbo Frame/Stream conventions
