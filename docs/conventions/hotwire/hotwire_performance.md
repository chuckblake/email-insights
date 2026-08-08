# Hotwire Performance


## Add `loading="lazy"` to all offscreen images -- never to the LCP image

```erb
<%# GOOD -- offscreen image with lazy loading and dimensions %>
<img src="<%= product.image_url %>"
     alt="<%= product.name %>"
     width="320" height="240"
     loading="lazy">
```

```erb
<%# BAD -- hero image (LCP) with lazy loading delays most important visual %>
<img src="<%= @hero.image_url %>"
     alt="<%= @hero.title %>"
     width="1200" height="600"
     loading="lazy">
```

## Always set `width` and `height` on every `<img>` to prevent CLS

```erb
<%# BAD -- no dimensions, causes Cumulative Layout Shift %>
<img src="<%= product.image_url %>" alt="<%= product.name %>" loading="lazy">
```

## Preload and preconnect for LCP images

```erb
<%# In <head> %>
<link rel="preconnect" href="https://cdn.example.com">
<link rel="preload" as="image" href="<%= @hero.image_url %>">

<%# In body -- NO loading="lazy" %>
<img src="<%= @hero.image_url %>"
     alt="<%= @hero.title %>"
     width="1200" height="600">
```

Add a safety net script at the bottom of `<body>` in server-rendered HTML (not via JS -- Turbo navigation breaks dynamically injected scripts):

```html
<script>
  document.querySelectorAll('img[loading="lazy"]').forEach(function(img) {
    if (img.width > 640) img.removeAttribute('loading');
  });
</script>
```

```javascript
// BAD -- runs too late after Turbo navigation
document.addEventListener("turbo:load", () => {
  // Images already started loading with lazy attribute
})
```

## Use `data-turbo-permanent` on flash message containers

Prevents re-rendering across Turbo navigations. Use `notification_controller` for auto-dismiss.

```erb
<div id="flash_messages" data-turbo-permanent
     class="fixed top-4 right-4 z-50 space-y-2">
</div>

<%# Individual flash with auto-dismiss %>
<div data-controller="notification"
     data-notification-delay-value="5000"
     class="bg-green-50 border border-green-200 rounded-md p-4">
  <p><%= message %></p>
  <button data-action="notification#hide">Dismiss</button>
</div>
```

## Use `rack_test` driver for HTML-only specs, `cuprite` only when JS is needed

| Driver | When | Speed |
|--------|------|-------|
| `rack_test` | HTML-only flows, no JS | 10x faster |
| `cuprite` | Turbo Streams, Stimulus interactions | Headless browser |

```ruby
# GOOD -- fast, no JS needed
it "lists users", driver: :rack_test do
  create(:user, name: "Alice")
  visit admin_users_path
  expect(page).to have_content("Alice")
end

# GOOD -- JS required for Turbo Streams
RSpec.describe "Account sync", type: :system, js: true do
  it "shows real-time progress" do
    visit admin_account_path(account)
    click_button "Sync Data"
    within "#account_sync_status_#{account.id}" do
      expect(page).to have_content("Syncing Data")
    end
  end
end
```

## Never use `sleep` in system specs -- use Capybara waiting

```ruby
# BAD
click_button "Sync Data"
sleep 3
expect(page).to have_content("Done")

# GOOD -- Capybara waits automatically
click_button "Sync Data"
expect(page).to have_content("Done")

# GOOD -- explicit wait for slow operations
expect(page).to have_content("Done", wait: 10)
```

---

## Checklist

- [ ] All offscreen images have `loading="lazy"`
- [ ] LCP image does NOT have `loading="lazy"`
- [ ] LCP image has `<link rel="preload">` and `<link rel="preconnect">`
- [ ] Every `<img>` has `width` and `height` attributes
- [ ] Safety net script is in server-rendered HTML, not dynamically injected
- [ ] Flash container has `data-turbo-permanent` and `id="flash_messages"`
- [ ] System specs use `rack_test` unless JS is required
- [ ] No `sleep` in system specs -- use Capybara's built-in waiting
