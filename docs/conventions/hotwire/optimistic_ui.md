# Optimistic UI


## Only use optimistic UI when the action almost always succeeds and the result is predictable

| Use optimistic UI | Do NOT use optimistic UI |
|---|---|
| Toggling a simple boolean | Complex server-side validation |
| Appending to a list | Result depends on server-computed values |
| Clear client-side rollback path | No clean revert on failure |

```erb
<%# GOOD -- simple action, use standard Turbo indicator instead of optimistic UI %>
<%= f.submit "Subscribe", data: { turbo_submits_with: "Processing..." } %>
<%# Let the server respond before showing the result %>
```

## Follow the ULID + template pattern for optimistic prepends

1. Generate a client-side ULID before submission for deterministic DOM IDs
2. Pre-render the expected result in a `<template>` containing `<turbo-stream>` actions
3. On `turbo:submit-start`, clone the template and append to `<body>` (Turbo auto-executes)
4. Server responds with matching ULID -- Turbo 8 morph reconciles
5. On failure, remove the optimistic element

```erb
<%= form_with url: messages_path,
    data: {
      controller: "optimistic-message",
      action: "turbo:submit-start->optimistic-message#submit"
    } do |f| %>
  <%= f.hidden_field :ulid, value: "", data: { optimistic_message_target: "ulid" } %>
  <%= f.text_area :body, data: { optimistic_message_target: "body" } %>
  <%= f.submit "Send" %>
<% end %>

<template data-optimistic-message-target="template">
  <turbo-stream action="prepend" target="messages">
    <template>
      <div id="" class="message message--pending"
           data-optimistic-message-target="placeholder">
        <p></p>
      </div>
    </template>
  </turbo-stream>
</template>
```

```javascript
// optimistic_message_controller.js
submit(event) {
  const ulid = this.generateULID()
  this.ulidTarget.value = ulid

  const clone = this.templateTarget.content.cloneNode(true)
  const placeholder = clone.querySelector("[data-optimistic-message-target='placeholder']")
  placeholder.id = `message_${ulid}`
  placeholder.querySelector("p").textContent = this.bodyTarget.value

  document.body.appendChild(clone)  // Turbo auto-executes the stream
}
```

## Always handle failure -- remove optimistic elements on error

```javascript
// GOOD -- symmetric lock/unlock, revert on failure
submitStart(event) {
  this.submitTarget.disabled = true
  this.submitTarget.textContent = "Sending..."
}

submitEnd(event) {
  this.submitTarget.disabled = false
  this.submitTarget.textContent = "Send"

  if (!event.detail.success) {
    const el = document.getElementById(`message_${this.currentUlid}`)
    if (el) el.remove()
  }
}
```

```javascript
// BAD -- no unlock on failure, button stays disabled forever
submitStart(event) {
  this.submitTarget.disabled = true
}
```

## Never use `setTimeout` as proxy for completion -- listen to events

## Gate optimistic animations on cache previews

```javascript
connect() {
  if (document.documentElement.hasAttribute("data-turbo-preview")) return
  // Don't re-run optimistic UI on back-button visits
}
```

---

## Checklist

- [ ] Optimistic UI only used for high-success-rate, predictable actions
- [ ] ULID generated client-side and sent with form for morph reconciliation
- [ ] `<template>` contains `<turbo-stream>` actions, cloned on submit
- [ ] Submit button disabled/re-enabled symmetrically (both success and failure)
- [ ] Optimistic elements removed on server failure (422/500)
- [ ] No `setTimeout` for completion detection -- use Turbo events
- [ ] Animations gated with `data-turbo-preview` check
