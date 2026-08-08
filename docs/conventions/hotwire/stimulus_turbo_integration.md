# Stimulus + Turbo Integration


## Implement `teardown()` for visual reset, `disconnect()` for resource cleanup

These serve different purposes. `teardown()` resets visual state before Turbo caches the page. `disconnect()` cleans up timers, listeners, and references.

```javascript
// BAD -- visual state leaks into Turbo cache
export default class extends Controller {
  static targets = ["menu"]
  open() { this.menuTarget.classList.remove("hidden") }
  close() { this.menuTarget.classList.add("hidden") }
  disconnect() {
    // Only cleans up listeners -- cached page still shows menu open
  }
}
```

```javascript
// GOOD -- teardown resets visuals, disconnect cleans up resources
export default class extends Controller {
  static targets = ["menu"]
  open() { this.menuTarget.classList.remove("hidden") }
  close() { this.menuTarget.classList.add("hidden") }

  teardown() {
    this.close()  // Reset to clean initial state for cache
  }

  disconnect() {
    document.removeEventListener("click", this.boundClose)
  }
}
```

Register the global teardown dispatcher once:

```javascript
document.addEventListener("turbo:before-cache", () => {
  document.querySelectorAll("[data-controller]").forEach(el => {
    const controllers = el.dataset.controller.split(" ")
    controllers.forEach(name => {
      const ctrl = Stimulus.getControllerForElementAndIdentifier(el, name)
      if (ctrl?.teardown) ctrl.teardown()
    })
  })
})
```

## Use `data-action` for Turbo event binding -- never manual `addEventListener`

```erb
<%# BAD %>
<script>document.addEventListener("turbo:load", this.refresh.bind(this))</script>

<%# GOOD -- declarative %>
<div data-controller="panel"
     data-action="turbo:submit-end->panel#closeOnSuccess
                  turbo:load@document->panel#refresh
                  keydown.esc@document->panel#close">
```

| Turbo Event | Use For |
|-------------|---------|
| `turbo:before-cache` | `teardown()` -- reset transient UI state |
| `turbo:load` | Post-navigation initialization |
| `turbo:submit-start` | Disable inputs, show loading |
| `turbo:submit-end` | Re-enable inputs, close panels on success |
| `turbo:frame-load` | Post-load logic after frame updates |
| `turbo:before-stream-render` | Custom stream rendering (animations) |

## Close panels/modals on form success using `turbo:submit-end` + `event.detail.success`

Used by `modal_controller` and `slideout_panel_controller`:

```javascript
// BAD -- always closes regardless of outcome
handleSubmit() { this.close() }

// GOOD -- close only on success
closeOnSuccess(event) {
  if (event.detail.success) this.hide()
}
```

```erb
<%# Declarative binding %>
<form data-action="turbo:submit-end->slideout-panel#closeOnSuccess">
```

## Load Turbo Frame content from Stimulus using `loadFrame()` / `resetFrame()`

Pass URLs via Stimulus params. Always reset frame on close so next open gets fresh content.

```javascript
open(event) {
  event?.preventDefault()
  const src = event?.params?.src
  if (src) this.loadFrame(src)
  this.show()
}

loadFrame(src) {
  if (this.hasFrameTarget) {
    this.frameTarget.removeAttribute("complete")
    this.frameTarget.src = src
  }
}

resetFrame() {
  if (this.hasFrameTarget && this.frameTarget.hasAttribute("src")) {
    this.frameTarget.removeAttribute("complete")
    this.frameTarget.removeAttribute("src")
    this.frameTarget.innerHTML = this.frameTarget.dataset.placeholder || ""
  }
}

close() {
  this.hide()
  this.resetFrame()  // Next open gets fresh content
}
```

```erb
<button data-action="click->modal#open"
        data-modal-src-param="/records/<%= record.id %>">View</button>
```

## Turbo Streams auto-connect Stimulus and trigger value/target callbacks

When Turbo Streams insert or remove elements:
- `{name}TargetConnected` / `{name}TargetDisconnected` fire automatically
- Stream `replace`/`update` actions that change `data-*-value` attributes trigger `{name}ValueChanged`

Guard `ValueChanged` callbacks -- they may fire before `connect()`:

```javascript
static values = { count: { type: Number, default: 0 } }

countValueChanged(newCount) {
  if (!this.hasCountTarget) return  // May fire before connect
  this.countTarget.textContent = newCount
}
```

---

## Checklist

- [ ] Controllers that modify DOM beyond initial state implement `teardown()`
- [ ] Global `turbo:before-cache` dispatcher calls `teardown()` on all controllers
- [ ] Turbo events bound via `data-action`, not `addEventListener`
- [ ] Panel/modal close logic checks `event.detail.success`
- [ ] Frame content loaded via Stimulus params, frame reset on close
- [ ] `ValueChanged` callbacks guarded for pre-connect firing
