# Flash Messages


## Use the `stimulus-notification` controller for all flash messages

Flash messages use `stimulus-components/notification` (already pinned and registered). The controller handles auto-dismiss, slide-in animation, and manual close.

```erb
<%# GOOD — complete flash message with notification controller %>
<div data-controller="notification"
     data-notification-delay-value="5000"
     class="fixed top-4 right-4 z-50 max-w-sm w-full pointer-events-auto
            opacity-0 translate-x-6 transition transform duration-1000"
     data-transition-enter-from="opacity-0 translate-x-6"
     data-transition-enter-to="opacity-100 translate-x-0"
     data-transition-leave-from="opacity-100 translate-x-0"
     data-transition-leave-to="opacity-0 translate-x-6">
  <div class="flash-message flash-message--<%= type %>">
    <div class="flex-1 text-sm font-medium"><%= message %></div>
    <button data-action="notification#hide" class="text-current opacity-60 hover:opacity-100 cursor-pointer">
      <%# close icon SVG %>
    </button>
  </div>
</div>

<%# BAD — no Stimulus controller, no auto-dismiss, no animation %>
<div class="bg-green-100 p-4 rounded">
  <p><%= message %></p>
</div>
```

## Always include all four transition data attributes

The notification controller uses these to animate enter and leave:

| Attribute | Value |
|-----------|-------|
| `data-transition-enter-from` | `opacity-0 translate-x-6` |
| `data-transition-enter-to` | `opacity-100 translate-x-0` |
| `data-transition-leave-from` | `opacity-100 translate-x-0` |
| `data-transition-leave-to` | `opacity-0 translate-x-6` |

## Map flash type to CSS class via `flash-message--<%= type %>`

CSS classes live in `shared/flash.css`. The `type` comes from the Rails flash key (`notice`, `alert`, `warning`, etc.). Color variants reference design tokens from `shared/variables.css`.

## Use `data-notification-hidden-value="true"` for programmatic-only flashes

When a flash should not appear on page load but only via JavaScript event:

```erb
<%# GOOD — hidden by default, shown via CustomEvent %>
<div data-controller="notification"
     data-notification-hidden-value="true"
     data-action="flashNotice@window->notification#show"
     class="transition transform duration-1000 hidden"
     data-transition-enter-from="opacity-0 translate-x-6"
     data-transition-enter-to="opacity-100 translate-x-0"
     data-transition-leave-from="opacity-100 translate-x-0"
     data-transition-leave-to="opacity-0 translate-x-6">
  <p>Operation completed successfully!</p>
  <button data-action="notification#hide">Close</button>
</div>
```

Trigger from JavaScript: `window.dispatchEvent(new CustomEvent("flashNotice"))`.

## Configuration reference

| Attribute | Default | Description |
|-----------|---------|-------------|
| `data-notification-delay-value` | `3000` | Milliseconds before auto-dismiss |
| `data-notification-hidden-value` | `false` | Hide on connect (show programmatically) |

## Always provide a manual close button with `data-action="notification#hide"`

Users must be able to dismiss flash messages before the auto-dismiss timer fires.

```erb
<%# BAD — no close button %>
<div data-controller="notification">
  <p>This alert has no way to close it early</p>
</div>
```

## Checklist

- [ ] Flash message uses `data-controller="notification"`
- [ ] All four `data-transition-*` attributes present
- [ ] CSS class uses `flash-message--<%= type %>` for color variant
- [ ] Close button has `data-action="notification#hide"`
- [ ] `delay-value` set (default 3000ms, use 5000ms for important messages)
- [ ] Flash colors reference design tokens from `shared/variables.css`
- [ ] Programmatic flashes use `hidden-value="true"` with CustomEvent trigger
