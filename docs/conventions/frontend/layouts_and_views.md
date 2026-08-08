# Layouts and Views


## Know the four layouts and when each applies

| Layout | File | Used by |
|--------|------|---------|
| Application | `layouts/application.html.erb` | All public/user-facing controllers |
| Admin | `layouts/admin.html.erb` | `Admin::BaseController` and subclasses |
| Mailer HTML | `layouts/mailer.html.erb` | All mailers (HTML part) |
| Mailer Text | `layouts/mailer.text.erb` | All mailers (text part) |

Analytics snippets live in `layouts/beacons/` (`_google_tag_manager.html.erb`, `_posthog.html.erb`).

## Follow the application layout rendering order exactly

1. `<head>` — meta, CSRF, CSP, icons, stylesheets (`tailwind` + `application`), importmap JS
2. `yield :turbo_streams` — page-specific Turbo Stream subscriptions
3. Impersonation banner (conditional on `Current.impersonated_user`)
4. `shared/header` partial
5. Flash messages loop
6. `<main>` with `yield`
7. Variant switcher (conditional)
8. `shared/footer` partial
9. `<div id="modal">` — empty container for Turbo Frame modals
10. `shared/debug_panel` partial
11. `shared/admin_menu` partial (conditional on `show_admin_menu?`)

## Use `content_for` to inject into layouts — never modify layout files per-page

```erb
<%# GOOD — inject from view %>
<% content_for(:title) { @product.name } %>
<% content_for(:description) { @product.summary } %>
<% content_for(:turbo_streams) do %>
  <%= turbo_stream_from @conversation %>
<% end %>

<%# BAD — hardcoding in layout %>
<title>My App</title>
```

Available blocks: `:title`, `:description`, `:head`, `:turbo_streams`.

## Use the `shared/_modal` partial for modals — never duplicate overlay markup

```erb
<%# GOOD — reusable modal with block content %>
<%= render "shared/modal", id: "confirm-delete", auto_open: true do %>
  <h3 class="text-lg font-semibold">Are you sure?</h3>
  <p>This action cannot be undone.</p>
  <%= button_to "Delete", @item, method: :delete, class: "btn-danger" %>
<% end %>

<%# GOOD — modal with partial content %>
<%= render "shared/modal", id: "edit-profile",
    content_partial: "users/edit_form",
    content_locals: { user: @user } %>

<%# BAD — rebuilding modal structure in each view %>
<div class="fixed inset-0 z-50 ...">
  <div class="absolute inset-0 bg-black/60 ..."></div>
  <div class="relative bg-white rounded-lg ...">
    <%# rebuild close button, backdrop, transitions every time %>
  </div>
</div>
```

## Use `data-turbo-permanent` on overlays that must survive navigation

Debug panel and admin menu use this to preserve DOM state across Turbo Drive navigations.

```erb
<%# GOOD %>
<div id="debug_panel" data-turbo-permanent
     data-controller="panel"
     data-panel-storage-key-value="debug_panel"
     data-panel-start-hidden-value="true"
     class="fixed bottom-4 right-4 z-[9999]">
  <%# panel content %>
</div>
```

## Admin layout uses `stylesheet_link_tag "admin"` — not `"tailwind"`

The admin layout has a flex two-column design: sidebar + main content. The `id="flash_messages"` container is a Turbo Stream target for broadcast messages.

```erb
<body class="admin-layout">
  <%= render sidebar_partial %>
  <div class="admin-main">
    <%= render "admin/shared/header" %>
    <main class="admin-content">
      <div id="flash_messages" class="notification-container space-y-2">
        <% flash.each do |type, msg| %>
          <%= render "admin/shared/flash_message", type: type, message: msg %>
        <% end %>
      </div>
      <%= yield %>
    </main>
  </div>
</body>
```

## Shared partials reference

| Partial | Purpose |
|---------|---------|
| `shared/_header` | Site header (stub — customize per app) |
| `shared/_footer` | Site footer (stub — customize per app) |
| `shared/_flash_message` | Toast with Stimulus `notification` controller |
| `shared/_modal` | Reusable modal with backdrop + Stimulus `modal` controller |
| `shared/_user_menu` | Logged-in user dropdown |
| `shared/_oauth_buttons` | Google/LinkedIn OAuth sign-in buttons |
| `shared/_impersonation_banner` | Yellow banner when admin is impersonating |
| `shared/_debug_panel` | Dev tools overlay (always rendered, starts hidden) |
| `shared/_admin_menu` | Floating admin quick-nav on public pages |

Header and footer are stubs with commented example structure. Each app customizes these.

## Checklist

- [ ] Page uses `content_for(:title)` (see page_titles.md)
- [ ] Turbo Stream subscriptions injected via `content_for(:turbo_streams)`
- [ ] Modals use `shared/_modal` partial (not hand-built)
- [ ] Admin layout uses `stylesheet_link_tag "admin"` (not `"tailwind"`)
- [ ] Persistent overlays use `data-turbo-permanent`
- [ ] Flash messages rendered via loop in layout (not per-view)
- [ ] Header/footer customized from stubs (not rebuilt from scratch)
