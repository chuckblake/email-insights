# Interactive Overlays


## Use the correct overlay type for the interaction

| Type | Controller | Use for | Animation |
|------|-----------|---------|-----------|
| **Modal** | `modal_controller` | Confirmations, forms, detail views | 150ms opacity + scale |
| **Slideout panel** | `slideout_panel_controller` | Bulk operations, edit forms, detail views | 300ms translate |
| **Dropdown** | `dropdown_controller` | Action menus on rows/buttons | Instant (no animation) |

## Always support all three dismiss methods for modals

X button, backdrop click, and Escape key. Users expect all three.

```erb
<%# GOOD — complete modal with all dismiss methods %>
<div data-controller="modal">
  <button data-action="modal#open" class="admin-button admin-button--primary admin-button--md">
    Open Modal
  </button>

  <div data-modal-target="dialog" class="modal-container hidden">
    <div data-modal-target="backdrop"
         data-action="click->modal#close"
         class="modal-backdrop opacity-0"></div>
    <div data-modal-target="panel" class="modal-panel modal-panel--md opacity-0 scale-95">
      <button type="button" class="modal-close"
              data-action="modal#close" aria-label="Close modal">
        <%# X icon SVG %>
      </button>
      <div class="p-6"><%# content %></div>
    </div>
  </div>
</div>

<%# BAD — no backdrop, no close button, no escape %>
<div data-controller="modal">
  <button data-action="modal#open">Open</button>
  <div data-modal-target="dialog" class="hidden">
    <div data-modal-target="panel">
      <p>Content with no way to close except refresh</p>
    </div>
  </div>
</div>
```

## Use the shared partials — never duplicate overlay markup

- Modal: `render "shared/modal", id: "confirm_modal" do ... end`
- Slideout panel: `render "admin/shared/slideout_panel"`

```erb
<%# GOOD — shared partial %>
<div data-controller="modal">
  <button data-action="modal#open">Open</button>
  <%= render "shared/modal", id: "confirm_modal" do %>
    <h2 class="text-lg font-semibold mb-4">Confirm</h2>
    <p>Are you sure?</p>
  <% end %>
</div>

<%# GOOD — auto-open modal that removes itself on close %>
<%= render "shared/modal", id: "auto_confirm", auto_open: true, remove_on_close: true do %>
  <p>Opens immediately and removes from DOM on close.</p>
<% end %>
```

## Use Stimulus `src-param` for dynamic URLs — not data attributes on the controller

This lets multiple triggers share one modal with different content.

```erb
<%# GOOD — multiple triggers, one modal %>
<div data-controller="modal">
  <% users.each do |user| %>
    <button data-action="click->modal#open"
            data-modal-src-param="<%= admin_user_path(user) %>">
      <%= user.email_address %>
    </button>
  <% end %>

  <div data-modal-target="dialog" class="modal-container hidden">
    <%# ... backdrop, panel ... %>
    <turbo-frame id="modal_content">
      <div class="p-6 space-y-3 animate-pulse"><%# skeleton placeholder %></div>
    </turbo-frame>
  </div>
</div>

<%# BAD — hardcoded src, can't reuse for different records %>
<div data-controller="modal" data-modal-src-value="/users/1">
  <button data-action="modal#open">View User</button>
</div>
```

Backend renders a matching Turbo Frame:

```erb
<%= turbo_frame_tag "modal_content" do %>
  <div class="p-6"><h2><%= @user.name %></h2></div>
<% end %>
```

## Always reset Turbo Frames on close — stale content causes bugs on reopen

The controllers call `resetFrame()` after close animation completes, clearing `src` and `complete` attributes and restoring placeholder HTML.

## Use slideout panel for bulk operations and admin detail views

Three ways to open a slideout:

```erb
<%# 1. Bulk operations — reads action from select, collects checked IDs %>
<select data-slideout-panel-target="actionSelect"
        data-action="change->slideout-panel#open">
  <option value="">Bulk Actions...</option>
  <option value="export">Export</option>
</select>

<%# 2. Src param — loads specific URL %>
<button data-action="click->slideout-panel#openWithSrc"
        data-slideout-panel-src-param="<%= admin_user_path(user) %>">
  View Details
</button>

<%# 3. Link-based — Turbo Frame handles loading %>
<a href="<%= edit_admin_user_path(user) %>"
   data-turbo-frame="slideout_panel_frame"
   data-action="click->slideout-panel#openPanel">Edit</a>
```

Auto-close on form success:

```erb
<%= form_with model: @user,
    data: { action: "turbo:submit-end->slideout-panel#closeOnSuccess" } do |f| %>
```

## Place trigger and dialog in the same `data-controller` scope

The button and overlay markup must be inside the same controller element.

## Use `click->dropdown#toggle` on a button inside the controller — not on the controller element

```erb
<%# GOOD %>
<div data-controller="dropdown" class="relative">
  <button data-action="click->dropdown#toggle"
          class="admin-button admin-button--secondary admin-button--sm">Actions</button>
  <div data-dropdown-target="menu"
       class="hidden absolute right-0 mt-2 w-48 bg-white rounded-md shadow-lg z-10">
    <%= link_to "Edit", edit_path, class: "block px-4 py-2 text-sm hover:bg-gray-100" %>
  </div>
</div>

<%# BAD — toggle on controller element conflicts with click-outside listener %>
<div data-controller="dropdown" data-action="click->dropdown#toggle">...</div>
```

## Animation CSS classes reference

**Modal:** `dialog: hidden`, `backdrop: opacity-0 -> opacity-100`, `panel: opacity-0 scale-95 -> opacity-100 scale-100`. Close reverses, then `hidden` after 150ms.

**Slideout:** `panel: translate-x-full -> (removed)`, `overlay: hidden opacity-0 -> (both removed)`. Close re-adds classes, then `hidden` after 300ms.

## Checklist

- [ ] Modal has all three dismiss methods (X button, backdrop click, Escape)
- [ ] Uses shared partial (`shared/_modal` or `admin/shared/_slideout_panel`)
- [ ] Dynamic URLs use `src-param` pattern on trigger elements
- [ ] Turbo Frames reset on close
- [ ] Body scroll locked for modals and slideout panels
- [ ] Trigger and dialog in same `data-controller` scope
- [ ] Dropdown toggle on button inside controller (not on controller element)
- [ ] Forms inside overlays use `turbo:submit-end` for auto-close on success
