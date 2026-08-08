# Stimulus Patterns
## Use `static values` for all controller state -- never query DOM on `connect()`

The server renders data attributes; the controller reads them declaratively. Always declare type and default together for non-String values.

```javascript
// BAD -- queries DOM for initial state
connect() {
  const selected = this.element.querySelector("input[type=radio]:checked")
  if (selected) this.matchByValue(selected.value)
}
```

```javascript
// GOOD -- server provides state via values
static values = { default: String }

connect() {
  if (this.hasDefaultValue) this.revealByValue(this.defaultValue)
}
```

```erb
<div data-controller="reveal"
     data-reveal-default-value="<%= model.discount_type || 'percent' %>">
```

Always use typed defaults to eliminate conditionals:

```javascript
// BAD
static values = { delay: Number }
connect() {
  const delay = this.hasDelayValue ? this.delayValue : 5000
}

// GOOD
static values = { delay: { type: Number, default: 5000 } }
connect() {
  if (this.delayValue > 0) setTimeout(() => this.hide(), this.delayValue)
}
```

## Always pair `connect()` with `disconnect()` for cleanup

Clear timers, remove manual listeners, nullify references. Store bound references for removal.

```javascript
// BAD -- memory leak, no cleanup
connect() {
  this.timeout = setTimeout(() => this.hide(), this.delayValue)
  document.addEventListener("keydown", this.handleEscape)
}
```

```javascript
// GOOD -- paired lifecycle
connect() {
  this.handleEscape = this.handleEscape.bind(this)
  document.addEventListener("keydown", this.handleEscape)
  this.timeout = setTimeout(() => this.hide(), this.delayValue)
}

disconnect() {
  document.removeEventListener("keydown", this.handleEscape)
  if (this.timeout) clearTimeout(this.timeout)
}
```

## Wrap ALL interacting elements inside the controller's `data-controller` element

Actions outside the scope silently fail -- no error, no warning. This is the #1 Stimulus debugging trap.

```erb
<%# BAD -- button outside scope, click silently does nothing %>
<%= admin_page_header do %>
  <%= link_to new_path, data: { action: "click->slideout-panel#show" } do %>
    New Item
  <% end %>
<% end %>

<div data-controller="slideout-panel"><%# panel here %></div>
```

```erb
<%# GOOD -- controller wraps everything that references it %>
<div data-controller="slideout-panel"
     data-action="keydown.esc@document->slideout-panel#closeOnEscape">
  <%= admin_page_header do %>
    <%= link_to new_path, data: { action: "click->slideout-panel#show" } do %>
      New Item
    <% end %>
  <% end %>
  <%= render "admin/shared/slideout_panel" %>
</div>
```

## Never split a controller's targets across separate partials at the same DOM level

Actions outside scope silently fail (covered above). Targets have the same rule but cause a **loud error**: `Missing target element "X" for "Y" controller`. If a controller needs targets in multiple partials, those partials must render _inside_ the controller element — not as siblings.

```erb
<%# BAD — targets in a sibling partial, outside controller scope %>
<header data-controller="mobile-menu">
  <button data-mobile-menu-target="hamburger">☰</button>
</header>
<%= render "shared/mobile_drawer" %>  <%# has data-mobile-menu-target="menu" — ERROR %>
```

```erb
<%# GOOD — everything inside one controller scope %>
<div data-controller="mobile-menu">
  <header>
    <button data-mobile-menu-target="hamburger">☰</button>
  </header>
  <%= render "shared/mobile_drawer" %>  <%# targets resolve correctly %>
</div>
```

When a controller wraps multiple partials, place `data-controller` on a wrapper `<div>`, not on one of the partials.

## Extend existing controllers before creating new ones

If the new capability fits the existing controller's concept, add a method. The `reveal_controller` handles all visibility patterns (toggle, show, hide, value-based match).

```javascript
// BAD -- separate controller duplicating reveal logic
// radio_reveal_controller.js
export default class extends Controller {
  static targets = ["content"]  // same as reveal
  update(event) { /* duplicated show/hide logic */ }
}
```

```javascript
// GOOD -- extend reveal_controller with match()
// reveal_controller.js
match(event) {
  const value = event.params.match || event.target.value || event.target.dataset.value
  if (!value) return
  if (event.type === "click") event.preventDefault()
  this.revealByValue(value)
}
```

## Design actions to work with all trigger types (radios, selects, links, buttons)

Read values in priority order: Stimulus params > input value > dataset fallback. Only `preventDefault()` for click events.

```erb
<%# All of these work with the same match() action %>
<input type="radio" value="a" data-action="change->reveal#match">
<select data-action="change->reveal#match">
<a href="#" data-action="click->reveal#match" data-reveal-match-param="details">
<button data-action="click->reveal#match" data-reveal-match-param="settings">
```

## Use `data-action` over `addEventListener` -- use targets over `querySelector`

```erb
<%# BAD %>
<script>
  this.element.querySelector(".close-btn").addEventListener("click", ...)
</script>

<%# GOOD %>
<button data-action="click->panel#close">Close</button>
<div data-action="resize@window->panel#layout">
<div data-action="keydown.esc@document->panel#close">
```

Key action syntax: `event@target->controller#method`, keyboard filters: `keydown.enter`, `keydown.ctrl+s`, `keydown.esc@document`.

## Always use `requestSubmit()` instead of `submit()` from Stimulus

`submit()` bypasses HTML validation and Turbo form interception. `requestSubmit()` preserves both.

## Use `textarea_controller` for forms with textareas

The `textarea_controller` provides submit-on-enter (Shift+Enter for newlines), auto-resize to content, and post-submit reset. Wire it on any form:

```erb
<%= form_with url: path, data: {
    controller: "textarea",
    action: "turbo:submit-end->textarea#reset"
  } do |f| %>
  <%= f.text_area :content, rows: 3, class: "admin-input w-full",
      data: {
        textarea_target: "input",
        action: "keydown.enter->textarea#submitOnEnter input->textarea#resize"
      } %>
  <%= f.submit "Send", class: "admin-button admin-button--primary admin-button--md" %>
<% end %>
```

Configurable max height (default 150px): `data-textarea-max-height-value="200"`.

---

## Checklist

- [ ] All state in `static values` with typed defaults -- not DOM queries
- [ ] `connect()` paired with `disconnect()` for all timers, listeners, references
- [ ] `data-controller` element wraps all `data-action` elements that reference it
- [ ] All targets for a controller are inside that controller's DOM scope (no sibling partials)
- [ ] Checked for existing controller to extend before creating new one
- [ ] Actions accept multiple trigger types (radio, select, link, button)
- [ ] `data-action` used instead of `addEventListener` wherever possible
- [ ] `requestSubmit()` used for programmatic form submission, never `submit()`
- [ ] Never store API keys or tokens in Values (visible in DOM)
