# Turbo Drive


## Always use correct HTTP status codes for Turbo responses

Turbo ignores responses with wrong status codes. Rails defaults handle redirects, but you must explicitly set 422 on validation failure.

```ruby
# GOOD
def create
  @record = Record.new(record_params)
  if @record.save
    redirect_to @record, notice: "Created."  # Rails sends 303 automatically
  else
    render :new, status: :unprocessable_content  # 422 -- Turbo re-renders form
  end
end
```

```ruby
# BAD -- 200 on validation failure, Turbo treats as success
def create
  @record = Record.new(record_params)
  if @record.save
    render :show, status: :ok      # Turbo won't update URL or history
  else
    render :new                     # 200 -- Turbo won't re-render the form
  end
end
```

| Outcome | Status | Method |
|---------|--------|--------|
| Successful mutation (POST/PATCH/DELETE) | 303 See Other | `redirect_to` (automatic) |
| Validation failure | 422 Unprocessable Content | `render :action, status: :unprocessable_content` |

## Clean transient UI state in `turbo:before-cache`

Turbo snapshots the page before navigating away. Open dropdowns, active animations, and loading indicators get frozen into the cache and reappear on back-button visits.

```javascript
// GOOD -- remove transient state before caching
document.addEventListener("turbo:before-cache", () => {
  document.querySelectorAll("[data-transient]").forEach(el => el.remove())
  document.querySelectorAll(".dropdown--open").forEach(el => {
    el.classList.remove("dropdown--open")
  })
})
```

```javascript
// BAD -- no cleanup, open dropdown gets cached
showDropdown() {
  this.menuTarget.classList.add("dropdown--open")
  // Back-button visit shows dropdown frozen open
}
```

For Stimulus controllers, implement `teardown()` (see stimulus_turbo_integration.md).

## Skip animations on cache previews by checking `data-turbo-preview`

On back/forward visits, Turbo shows a cached preview with `data-turbo-preview` on `<html>`. Gate one-time animations:

```javascript
// GOOD
connect() {
  if (document.documentElement.hasAttribute("data-turbo-preview")) return
  this.element.classList.add("animate-fade-in")
}
```

## Use `data-turbo-submits-with` for submit button loading states

Prefer the built-in Turbo 8 attribute over custom Stimulus controllers for simple submit indicators.

```erb
<%# GOOD -- built-in, zero JS %>
<%= f.submit "Save", data: { turbo_submits_with: "Saving..." } %>
```

For complex indicators (multiple elements, spinners), use `turbo:submit-start` / `turbo:submit-end`:

```erb
<%# GOOD -- custom multi-element indicator via Stimulus %>
<%= form_with model: @record,
    data: {
      controller: "form-status",
      action: "turbo:submit-start->form-status#submitStart turbo:submit-end->form-status#submitEnd"
    } do |f| %>
```

```javascript
// form_status_controller.js
submitStart(event) {
  this.submitButtonTarget.disabled = true
  this.spinnerTarget.classList.remove("hidden")
}
submitEnd(event) {
  this.submitButtonTarget.disabled = false
  this.spinnerTarget.classList.add("hidden")
}
```

---

## Checklist

- [ ] Validation failures use `status: :unprocessable_content` (422)
- [ ] Transient UI state cleaned in `turbo:before-cache`
- [ ] Animations gated with `data-turbo-preview` check
- [ ] Submit buttons use `data-turbo-submits-with` for simple cases
- [ ] Custom submit indicators pair `turbo:submit-start` with `turbo:submit-end`
