# Admin UI Patterns
## Always use the highest abstraction layer that fits

Admin views have four layers. Pick the highest one that handles your case.

| Layer | Use when | Example |
|-------|----------|---------|
| **CSS classes** (`.admin-*`) | Pattern appears 3+ times or 5+ utilities | `.admin-card`, `.admin-badge--green` |
| **Ruby helpers** (`Admin::ComponentsHelper`) | Component needs smart defaults or is one element | `admin_badge("Active")`, `admin_button_to(...)` |
| **Shared partials** (`admin/shared/*`) | Multi-element HTML with content slots | `render "admin/shared/table_header"` |
| **Layouts** | Page-level structure | Already handled by `admin` layout |

## Always follow the admin page skeleton

Every admin page renders breadcrumb, then page header, then content.

```erb
<%# GOOD %>
<%= render "admin/shared/breadcrumb", title: "Users" %>
<%= admin_page_header(title: "Users", description: "Manage user accounts") do %>
  <%= admin_button_to "New User", new_admin_user_path, icon: :plus %>
<% end %>
<div class="admin-table">
  <%# table content %>
</div>
```

```erb
<%# BAD — missing breadcrumb, raw Tailwind, no helpers %>
<div class="flex justify-between items-center mb-8">
  <h1 class="text-3xl font-bold text-gray-900">Users</h1>
  <a href="<%= new_admin_user_path %>" class="inline-flex items-center px-4 py-2 bg-indigo-600 text-white rounded-md">New User</a>
</div>
```

## Use BEM naming for all admin CSS: `admin-{block}__{element}--{modifier}`

The `admin-` prefix prevents collisions with application-side styles.

```
.admin-card              /* block */
.admin-card__title       /* element */
.admin-button--primary   /* modifier */
```

## Use `admin_badge` helper — never hand-write badge markup

The helper auto-maps text to colors. Specify `variant:` only for non-standard terms.

```erb
<%# GOOD — auto-mapping %>
<%= admin_badge("Active") %>        <%# green %>
<%= admin_badge(user.role.humanize) %>

<%# GOOD — explicit variant for non-standard text %>
<%= admin_badge("Premium", variant: :blue) %>

<%# BAD — manual BEM when helper exists %>
<span class="admin-badge admin-badge--green">Active</span>

<%# BAD — raw Tailwind %>
<span class="inline-flex rounded-full px-2.5 py-0.5 text-xs font-medium bg-green-100 text-green-800">Active</span>
```

**Auto-mapping:** green (active/completed/paid/success), red (failed/error/rejected), yellow (pending/warning/draft), purple (admin/superadmin), gray (inactive/cancelled/free/member), blue (processing/in_progress/info).

## Use `admin_card` and `admin_stat_card` helpers — never raw-Tailwind card markup

```erb
<%# GOOD %>
<%= admin_card(title: "Account Details") do %>
  <%= admin_detail_list do %>
    <%= admin_detail_item(label: "Name", value: @account.name) %>
    <%= admin_detail_item(label: "Status") { admin_badge(@account.paid? ? "Paid" : "Free") } %>
  <% end %>
<% end %>

<%# GOOD — stat cards in a grid %>
<div class="admin-grid">
  <%= admin_stat_card(label: "Total Users", value: @user_count) %>
  <%= admin_stat_card(label: "Revenue", value: "$48.2k", icon: :chart) %>
</div>

<%# BAD — raw Tailwind %>
<div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
  <h3 class="text-lg font-semibold text-gray-900 mb-4">Account Details</h3>
</div>
```

## Use `admin_button` / `admin_button_to` helpers — never inline Tailwind for buttons

```erb
<%# GOOD %>
<%= admin_button_to "New User", new_admin_user_path, icon: :plus %>
<%= admin_button_to "Cancel", admin_users_path, variant: :secondary %>
<%= admin_button "Delete", variant: :danger, data: { turbo_confirm: "Are you sure?" } %>

<%# GOOD — icon buttons in table action groups %>
<div class="admin-action-group">
  <%= link_to admin_user_path(user), class: "admin-icon-button admin-icon-button--view", title: "View" do %>
    <%= admin_icon(:eye, size: "w-4 h-4") %>
  <% end %>
</div>

<%# BAD %>
<a href="..." class="inline-flex items-center justify-center rounded-md font-medium bg-indigo-600 text-white px-4 py-2 text-sm">Save</a>
```

## Use div-based CSS Grid tables — never HTML `<table>` for interactive admin tables

Structure: `.admin-table` > `table_header` partial > `.admin-table__body` > `table_row` partial > `grid grid-cols-12` cells.

```erb
<%# GOOD %>
<div class="admin-table">
  <%= render "admin/shared/table_header", columns: [
    { label: "Name", col_span: "col-span-5" },
    { label: "Status", col_span: "col-span-3" },
    { label: nil, col_span: "col-span-4" }
  ] %>
  <div class="admin-table__body">
    <% @items.each do |item| %>
      <%= render "admin/shared/table_row" do %>
        <div class="col-span-5"><%= item.name %></div>
        <div class="col-span-3"><%= admin_badge(item.status) %></div>
        <div class="col-span-4">...</div>
      <% end %>
    <% end %>
  </div>
</div>
```

## Always pass locals explicitly to shared partials — never rely on instance variables

```erb
<%# GOOD %>
<%= render "admin/shared/page_header", title: "Users", description: "Manage users" %>

<%# BAD — implicit coupling via instance variables %>
<%= render "admin/shared/page_header" %>
```

## Use `table_empty_state` partial for empty tables — never inline empty states

```erb
<%# GOOD %>
<%= render "admin/shared/table_empty_state",
    icon: :users, title: "No users found",
    description: "Users will appear here when created." %>

<%# BAD %>
<% if @users.empty? %>
  <p class="text-center text-gray-500 py-12">No users found.</p>
<% end %>
```

## Name partials and DOM IDs by current purpose — not original purpose

If a component becomes general-purpose, rename it. Example: `bulk_operation_form` became `slideout_panel_frame`.

## Component helpers reference

| Helper | Purpose |
|--------|---------|
| `admin_card(title:, padding:, &block)` | Card container |
| `admin_stat_card(label:, value:, icon:)` | Dashboard stat |
| `admin_badge(text, variant:)` | Status badge with auto-color |
| `admin_button(text, variant:, size:, icon:)` | Button tag |
| `admin_button_to(text, url, ...)` | Link styled as button |
| `admin_page_header(title:, description:, back_link:, &block)` | Page header (also sets `content_for(:title)`) |
| `admin_detail_list(&block)` / `admin_detail_item(label:, value:)` | Key-value display |
| `admin_icon(name, size:)` | Inline SVG icon |
| `sortable_column(column, title, path_helper:)` | Sortable table header |

Helper files: `app/helpers/admin/components_helper.rb`, `tables_helper.rb`, `icons_helper.rb`. Auto-included via `Admin::BaseController`.

## Semantic color conventions

| Color | Meaning |
|-------|---------|
| **Indigo** | Primary actions, selected states, focus rings |
| **Green** | Success, active, completed |
| **Blue** | Processing, info |
| **Red/Rose** | Errors, destructive actions |
| **Yellow** | Warnings, pending |
| **Purple** | Admin/special roles |
| **Gray** | Neutral, inactive, disabled |

## Use `render layout: "admin/shared/resource_index"` for all index pages with search + filters

The shared resource index layout provides: breadcrumb, page header, search bar, filter dropdown, active filter badges, and yields the table. Every admin index page should use this.

```erb
<%# GOOD — standardized resource index %>
<% content_for :admin_actions do %>
  <%= link_to "New User", new_admin_user_path, class: "..." %>
<% end %>

<% content_for :admin_filters do %>
  <%= render "admin/users/filters" %>
<% end %>

<% content_for :admin_filter_badges do %>
  <%= admin_active_filters([:roles, :statuses, :date_range], clear_path: admin_users_path) %>
<% end %>

<%= render layout: "admin/shared/resource_index", locals: {
  title: "Users", description: "Manage user accounts",
  search_url: admin_users_path, search_placeholder: "Search by name or email..."
} do %>
  <%# Table content here %>
<% end %>
```

**Locals:**
- `title:` — page heading
- `description:` — subtitle text
- `search_url:` — form action URL
- `search_placeholder:` — input placeholder
- `clear_path:` — URL for "Clear all" badge link (defaults to `search_url`)

**Content blocks:**
- `content_for :admin_actions` — header buttons (New, Import, etc.)
- `content_for :admin_filters` — per-resource filter partial
- `content_for :admin_filter_badges` — active filter badges via `admin_active_filters`

## Use `Admin::FilterHelper` for filter fields — never hand-write filter markup

Per-resource filter partials declare filters using helpers. The helpers handle checked/selected state from params, consistent styling, and auto-submit wiring.

```erb
<%# app/views/admin/users/_filters.html.erb %>
<%= admin_filter_checkboxes "Role", :roles, %w[admin user] %>
<%= admin_filter_checkboxes "Status", :statuses, %w[active deactivated expired] %>
<%= admin_filter_toggle "Paid only", :paid %>
<%= admin_filter_select "Joined", :date_range %>
```

**Filter helpers:**

| Helper | Purpose | Param shape |
|--------|---------|-------------|
| `admin_filter_checkboxes(label, param, options)` | Multi-select checkbox group | `?roles[]=admin&roles[]=startup` |
| `admin_filter_select(label, param, options)` | Single-select dropdown | `?date_range=week` |
| `admin_filter_toggle(label, param)` | Boolean on/off checkbox | `?paid=true` |
| `admin_active_filters(keys, clear_path:)` | Removable badge pills | Reads from params |

Options can be an array (`%w[admin startup]`) or hash (`{ "Label" => "value" }`).

## Adding search + filters to a new admin resource

Model concerns (`Searchable`, `Filterable`) are documented in `docs/conventions/data_layer/searching.md` and `docs/conventions/data_layer/filtering.md`. The steps for wiring them into an admin index page:

1. **Model** — include concerns and declare (see `data_layer/searching.md`, `data_layer/filtering.md`):
   ```ruby
   include Searchable
   include Filterable
   searchable_by :name, :email
   filterable_by status: :enum, created_at: :date_range
   ```

2. **View** — create `_filters.html.erb` and wrap index in shared layout:
   ```erb
   <%# _filters.html.erb %>
   <%= admin_filter_checkboxes "Status", :statuses, %w[active inactive] %>
   <%= admin_filter_select "Created", :date_range %>
   ```

3. **Controller** — chain search + filter:
   ```ruby
   @records = Model.search(params[:search]).filter_by(params).order(...).page(...)
   ```

## Checklist

- [ ] Index pages use `render layout: "admin/shared/resource_index"` with search + filters
- [ ] Filter fields use `Admin::FilterHelper` methods (not hand-written markup)
- [ ] Model includes `Searchable` + `Filterable` (see `data_layer/searching.md`, `data_layer/filtering.md`)
- [ ] Controller chains `.search().filter_by().order().page()`
- [ ] Breadcrumb partial rendered (handled by resource_index layout)
- [ ] Page header with action buttons (via `content_for :admin_actions`)
- [ ] BEM component classes for structural elements (not raw Tailwind)
- [ ] Tables use `.admin-table` with `table_header` partial
- [ ] Status badges use `admin_badge` helper
- [ ] Buttons use `admin_button` / `admin_button_to` helpers
- [ ] Partials receive explicit locals (no instance variable coupling)
- [ ] No inline `<style>` blocks
