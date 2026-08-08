# Data Tables

## Use div-based CSS Grid tables — never HTML `<table>` or inline flex/width styles

Both admin and application layouts use the same structural pattern: a container div, a header row partial, a body div with row partials, each row using `grid grid-cols-12` cells.

**The grid is the ONLY supported layout.** The `.admin-table__header` and `.admin-table__row` CSS classes do not set `display: flex` — they only provide padding, borders, and hover styles. Layout comes from the `grid grid-cols-12 gap-4` div inside each row.

```erb
<%# BAD — inline widths and flex. Will stack vertically because admin-table__row is not flex. %>
<div class="admin-table__header">
  <div class="admin-table__header-cell" style="width: 60px;">ID</div>
  <div class="admin-table__header-cell" style="flex: 2;">Name</div>
</div>
<div class="admin-table__row">
  <div class="admin-table__cell" style="width: 60px;">#1</div>
  <div class="admin-table__cell" style="flex: 2;">Acme</div>
</div>
```

```erb
<%# GOOD — use shared partials + grid cols-12 %>
<%= render "admin/shared/table_header", columns: [
  { label: "ID",   col_span: "col-span-1" },
  { label: "Name", col_span: "col-span-9" },
  { label: nil,    col_span: "col-span-2" }
] %>
<div class="admin-table__body">
  <%= render "admin/shared/table_row" do %>
    <div class="col-span-1"><span class="admin-table__cell">#1</span></div>
    <div class="col-span-9"><span class="admin-table__cell">Acme</span></div>
    <div class="col-span-2"><%# actions %></div>
  <% end %>
</div>
```

Two CSS class families exist:

| Context | CSS classes | Helper | Icon theme |
|---------|------------|--------|------------|
| Application (user-facing) | `.data-table`, `.data-table__*` | `TablesHelper#sortable_column` | `:svg` (default) |
| Admin panel | `.admin-table`, `.admin-table__*` | `TablesHelper#sortable_column` | `:tabler` (set by `Admin::BaseController`) |

Both contexts share a single `sortable_column` helper in `TablesHelper`. The `icon()` dispatcher renders the correct icon family based on `@icon_theme` set by the controller.

## Use `Sortable` declarations plus `sorted_by(params)` — never interpolate raw params into ORDER BY

```ruby
# GOOD
def index
  sort_state = Model.sort_state(params)

  @records = Model.sorted_by(params).page(params[:page]).per(20)
  @sort_column = sort_state[:column]        # Required by sortable_column helper
  @sort_direction = sort_state[:direction]  # Required by sortable_column helper
end

# BAD — SQL injection risk
.order("#{params[:sort]} #{params[:direction]}")
```

Declare allowed sort keys on the model:

```ruby
class Account < ApplicationRecord
  include Sortable

  sortable_by :id, :name, :created_at, users_count: :scope,
    default: { column: :created_at, direction: :desc }
end
```

## Always set `@sort_column` and `@sort_direction` from `.sort_state(params)`

`TablesHelper#sortable_column` reads these instance variables to show the current sort state and toggle direction. Without them, sort indicators won't appear.

## Always wrap tables in a Turbo Frame for partial updates

```erb
<%= turbo_frame_tag "documents_table" do %>
  <div class="data-table">
    <%= render "shared/table_header",
        columns: [
          { label: "Name", col_span: "col-span-3", sortable: true,
            key: "name", path_helper: :documents_path, frame: "documents_table" },
          { label: "Created", col_span: "col-span-2", sortable: true,
            key: "created_at", path_helper: :documents_path, frame: "documents_table" },
          { label: nil, col_span: "col-span-2" }
        ] %>

    <div class="data-table__body">
      <% @records.each do |record| %>
        <%= render "shared/table_row" do %>
          <div class="col-span-3">
            <span class="data-table__cell font-medium text-foreground"><%= record.name %></span>
          </div>
          <div class="col-span-2">
            <span class="data-table__cell"><%= record.created_at.strftime("%b %d, %Y") %></span>
          </div>
          <div class="col-span-2">
            <%# action buttons %>
          </div>
        <% end %>
      <% end %>
    </div>
  </div>
<% end %>
```

Admin variant uses the same structure with `admin-table` classes and `admin/shared/` partials:

```erb
<%= turbo_frame_tag "admin_users_table" do %>
  <div class="admin-table">
    <%= render "admin/shared/table_header", columns: [...] %>
    <div class="admin-table__body">
      <% @users.each do |user| %>
        <%= render "admin/shared/table_row" do %>
          <%# cells %>
        <% end %>
      <% end %>
    </div>
  </div>
<% end %>
```

## Always use `data: { turbo_action: "advance" }` on sortable links

Without this, the URL won't update when sorting — breaking shareable links, back/forward navigation, and bookmarks. The `sortable_column` helper adds this automatically.

## Column configuration reference

Each column hash in the `columns` array accepts:

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| `label` | String | No | Display text (`nil` for actions column) |
| `col_span` | String | No | Tailwind grid class (default: `col-span-2`) |
| `sortable` | Boolean | No | Enable sorting |
| `key` | String | If sortable | Database column name to sort by |
| `path_helper` | Symbol | If sortable | Route helper for the index action |
| `path_args` | Array | No | Additional route args for nested resources |
| `frame` | String | No | Turbo frame ID if different from parent |

When display name differs from database column, set `key` to the actual column:

```erb
{ label: "Status", sortable: true, key: "status_updated_at", path_helper: :documents_path }
```

## Use `sortable_column` helper — never hand-build sort links

`TablesHelper` (`app/helpers/tables_helper.rb`):

```ruby
sortable_column(column, title = nil, path_helper:, path_args: [], frame: nil)
```

Uses `icon()` for sort chevrons — renders SVG icons in the app layout, Tabler icons in admin (based on `@icon_theme`). Merges current query params to preserve pagination/filters and adds `data-turbo-action: "advance"` automatically.

For how to declare sortable model APIs, including association-backed and delegated custom sorts, see `docs/conventions/data_layer/sorting.md`.

## Use the `table_empty_state` partial for empty tables — never inline empty states

**Application:**

```erb
<div class="data-table">
  <%= render "shared/table_empty_state",
      icon: "description",
      title: "No documents yet",
      description: "Documents will appear here once you upload company updates.",
      action_path: new_document_path,
      action_label: "Upload Document" %>
</div>
```

**Admin:**

```erb
<div class="admin-table">
  <%= render "admin/shared/table_empty_state",
      icon: :building,
      title: "No companies",
      description: "Get started by creating a company." %>
</div>
```

## CSS classes reference

### Application: `.data-table` (in `shared/tables.css`)

Uses semantic design tokens (`bg-card`, `text-foreground`, `border-border`, `bg-muted`) — automatically adapts to light/dark themes.

| Class | Purpose |
|-------|---------|
| `.data-table` | Container with card background, rounded corners, border |
| `.data-table__header` | Header row with muted background |
| `.data-table__header-cell` | Header text styling |
| `.data-table__body` | Row container with dividers |
| `.data-table__row` | Row with hover state |
| `.data-table__cell` | Cell text styling |
| `.data-table__empty` | Empty state container |

### Admin: `.admin-table` (in `admin/tables.css`)

Uses Tailwind palette directly (`bg-white`, `bg-gray-50`, `text-gray-500`).

Same structure, prefixed with `admin-table__`.

## Pagination

Use Kaminari pagination after the table body. Two themes exist:

| Context | Theme | Paginator partials |
|---------|-------|--------------------|
| Admin | `"admin"` | `app/views/kaminari/admin/` — gray/indigo Tailwind palette |
| Application | `"app"` | `app/views/kaminari/app/` — semantic design tokens (`bg-card`, `border-border`, `bg-primary`) |

All pagination links include `data-turbo-action="advance"` so the browser URL updates when paginating.

### Basic pagination (page links only)

```erb
<%= paginate @records, theme: "admin" %>
```

### With entry count summary

Use `page_entries_info` alongside the paginator in a flex row — count left, pagination right:

```erb
<div class="flex items-center justify-between py-3">
  <div class="text-sm text-gray-500">
    <%= page_entries_info @records, entry_name: "company" %>
  </div>
  <%= paginate @records, theme: "admin" %>
</div>
```

This renders as: "Displaying companies **1 - 25** of **52** in total" on the left, page links on the right. The row sits outside the table card on the page background.

### Global config

`config/initializers/kaminari_config.rb` sets defaults:
- `default_per_page`: 25
- `max_per_page`: 100
- `window`: 2 (inner pagination window)

Override per-model with `paginates_per 50` in the model class.

## Partials reference

| Partial | Layout | Purpose |
|---------|--------|---------|
| `shared/_table_header` | App | Column headers with sortable links |
| `shared/_table_row` | App | Row wrapper with grid |
| `shared/_table_empty_state` | App | Empty state with icon, text, optional CTA |
| `admin/shared/_table_header` | Admin | Column headers with sortable links |
| `admin/shared/_table_row` | Admin | Row wrapper with grid |
| `admin/shared/_table_empty_state` | Admin | Empty state with icon, text, optional CTA |
| `admin/shared/_table_bulk_bar` | Admin | Bulk selection bar (admin only) |

## Checklist

- [ ] Model declares allowed sort keys with `sortable_by`
- [ ] Controller uses `.sorted_by(params)` instead of inline `order(...)`
- [ ] Controller sets `@sort_column` and `@sort_direction` from `.sort_state(params)`
- [ ] Table uses div-based grid (not HTML `<table>`)
- [ ] Table wrapped in `turbo_frame_tag` for partial page updates
- [ ] Sortable columns use `sortable_column` helper (not hand-built links)
- [ ] Column config includes `sortable: true`, `key:`, `path_helper:`, and `frame:` for sortable columns
- [ ] Empty state uses `table_empty_state` partial (not inlined)
- [ ] Non-sortable action columns use `{ label: nil }` with `sr-only` text
- [ ] App tables use `.data-table` classes; admin tables use `.admin-table` classes
- [ ] No inline `style="width:..."` or `style="flex:..."` — use `col-span-N` classes only
- [ ] Admin tables use `_table_header` and `_table_row` shared partials (not hand-built header/row divs)
