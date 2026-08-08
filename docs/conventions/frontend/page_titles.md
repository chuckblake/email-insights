# Page Titles


## Always set a browser title via `content_for(:title)` on every page

Both layouts render the title with sensible fallbacks:

```erb
<%# application.html.erb %>
<title><%= content_for(:title) || "EmailInsights" %></title>

<%# admin.html.erb %>
<title><%= content_for(:title) || "Admin - EmailInsights" %></title>
```

## Use `admin_page_header` for admin pages — it sets the title automatically

```erb
<%# GOOD — title set automatically with " - Admin" suffix %>
<%= admin_page_header(title: "Users", description: "Manage user accounts") %>
<%# Browser title: "Users - Admin" %>
```

No extra `content_for` needed when using the helper.

## Set `content_for :title` manually when using the partial directly

```erb
<%# GOOD — manual title when bypassing the helper %>
<% content_for :title, "Create New User - Admin" %>
<%= render "admin/shared/page_header", title: "Create New User", description: "..." %>

<%# BAD — using partial without setting title %>
<%= render "admin/shared/page_header", title: "Create New User" %>
<%# Browser title falls back to generic "Admin - EmailInsights" %>
```

## Set `content_for :title` as the first line of non-admin views

```erb
<%# GOOD %>
<% content_for :title, "Sign In" %>
<div class="min-h-screen ...">...</div>

<%# BAD — hardcoding title in layout %>
<title>My App</title>
<%# The layout already falls back to app name — use content_for instead %>
```

## Follow the title format conventions

| Area | Format | Example |
|------|--------|---------|
| Public pages | Page name only | `Privacy Policy` |
| Auth pages | Action name | `Sign In`, `Create Account` |
| Settings | Section + "Settings" | `Profile Settings`, `Password Settings` |
| Admin pages | `Title - Admin` (auto via helper) | `Users - Admin`, `Dashboard - Admin` |
| App Demo | Demo name | `Turbo Streams Demo`, `Forms Demo` |

## Checklist

- [ ] Every page sets a meaningful `content_for(:title)`
- [ ] Admin pages using `admin_page_header` — no extra work needed
- [ ] Admin pages using partial directly — manual `content_for :title, "Page - Admin"`
- [ ] Non-admin views set `content_for :title` as first line
- [ ] Title format matches convention table above
