# Stimulus Communication


## Choose the right communication pattern

| Need | Pattern | Example |
|------|---------|---------|
| Unknown receivers, one-to-many | Custom Events via `this.dispatch` | Form submission notifies list |
| Known parent-child, direct reference | Outlets | Dashboard reads job controller state |
| Query state without side effects | Callback in event detail | Consumer asks pricing controller for price |

## Use `this.dispatch()` for custom events -- always namespace with colon

`this.dispatch("submitted")` fires `form:submitted` (auto-prefixed with controller name), with `bubbles: true`. Any ancestor can listen via `data-action`.

```javascript
// BAD -- direct DOM coupling
submit() {
  document.querySelector("[data-controller='list']")
    .dispatchEvent(new Event("refresh"))
}
```

```javascript
// GOOD -- loose coupling via dispatch
submit() {
  this.dispatch("submitted", { detail: { id: this.idValue } })
}
```

```erb
<%# Any ancestor listens %>
<div data-action="form:submitted->list#refresh">
  <div data-controller="form">...</div>
  <div data-controller="list">...</div>
</div>
```

## Define event name constants to prevent typos across files

```javascript
// GOOD -- events.js
export const FORM_SUBMITTED = "form:submitted"
export const MODAL_CLOSED = "modal:closed"

// form_controller.js
import { FORM_SUBMITTED } from "../events"
this.element.dispatchEvent(
  new CustomEvent(FORM_SUBMITTED, { bubbles: true, detail: { id } })
)
```

## Use outlets for known parent-child relationships

Declare with `static outlets`, access via `this.nameOutlet` / `this.hasNameOutlet`. CSS selector goes in the HTML.

```javascript
// BAD -- fragile querySelector
updateJob() {
  const jobEl = document.querySelector("[data-controller='job']")
}

// GOOD -- structured outlet
export default class extends Controller {
  static outlets = ["job"]

  updateJob() {
    if (this.hasJobOutlet) this.jobOutlet.refresh()
  }
}
```

```erb
<div data-controller="dashboard" data-dashboard-job-outlet="#active-job">
  <div id="active-job" data-controller="job">...</div>
</div>
```

## Use callback events for querying state without side effects

```javascript
// consumer dispatches event with callback function
getPrice() {
  const event = new CustomEvent("pricing:query", {
    bubbles: true,
    detail: { callback: (price) => this.updateDisplay(price) }
  })
  this.element.dispatchEvent(event)
}

// producer responds via callback
queryPrice(event) {
  event.detail.callback(this.calculatePrice())
}
```

## Always try-catch async operations and report to Sentry

Never swallow errors. Log with controller identifier, report to Sentry with context.

```javascript
// BAD
async fetchData() {
  try {
    const response = await fetch(this.urlValue)
    this.data = await response.json()
  } catch (e) { /* silent failure */ }
}
```

```javascript
// GOOD
async fetchData() {
  try {
    const response = await fetch(this.urlValue)
    if (!response.ok) throw new Error(`HTTP ${response.status}`)
    this.data = await response.json()
  } catch (error) {
    console.error(`[${this.identifier}] fetch failed:`, error)
    if (window.Sentry) {
      Sentry.captureException(error, {
        tags: { controller: this.identifier },
        extra: { url: this.urlValue }
      })
    }
    this.showFallback()
  }
}
```

---

## Checklist

- [ ] Custom events use `this.dispatch()` (auto-namespaced, bubbles by default)
- [ ] Event name strings defined as constants in `events.js`
- [ ] Outlets used for known parent-child, not `querySelector`
- [ ] Callback pattern used for querying state without side effects
- [ ] All async operations wrapped in try-catch with Sentry reporting
- [ ] One controller, one concept -- no "page controllers"
