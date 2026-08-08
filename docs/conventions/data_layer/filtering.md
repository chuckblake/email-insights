# Filtering

## Use `Filterable` concern for declarative filtering — never inline WHERE chains in controllers

```ruby
class User < ApplicationRecord
  include Filterable
  filterable_by role: :enum, created_at: :date_range, confirmation: :scope
end

User.filter_by(roles: ["admin", "user"], date_range: "week")
User.filter_by({})  # returns all (no-op)
```

### Filter types

| Type | Declaration | SQL / Behavior |
|------|-------------|----------------|
| `:enum` | `role: :enum` | `WHERE role IN (values)`. Param key is pluralized: `roles`. |
| `:boolean` | `active: :boolean` | `WHERE active = true/false`. Param key is column name. |
| `:array` | `tags: :array` | `WHERE tags && ARRAY[values]::text[]`. PostgreSQL array overlap. |
| `:date_range` | `created_at: :date_range` | `WHERE created_at >= range_start`. Param key is `date_range`. |
| `:scope` | `confirmation: :scope` | Delegates to `filter_by_confirmation(value)` scope on the model. |

### Predefined date ranges

| Key | Range |
|-----|-------|
| `"today"` | `Date.current.all_day` |
| `"week"` | `1.week.ago..` |
| `"month"` | `1.month.ago..` |
| `"quarter"` | `3.months.ago..` |

### `:scope` filter type

Use `:scope` when the filter logic is too complex for the built-in types. Define a scope named `filter_by_{column}` on the model:

```ruby
class User < ApplicationRecord
  include Filterable
  filterable_by confirmation: :scope

  scope :filter_by_confirmation, ->(value) {
    case value
    when "confirmed" then where.not(confirmed_at: nil)
    when "unconfirmed" then where(confirmed_at: nil)
    else all
    end
  }
end
```

The `:scope` type delegates to your scope when the param is present, skips when blank. Your scope receives the raw param value — parse or switch on it as needed.

## Use `Admin::FilterHelper` for filter UI in admin views

The helper generates consistent filter field HTML for admin index pages. Available methods:

| Helper | Purpose | Example |
|--------|---------|---------|
| `admin_filter_checkboxes(label, param_name, options)` | Multi-select checkbox group for enum/array filters | `admin_filter_checkboxes("Role", :roles, User.roles.keys)` |
| `admin_filter_select(label, param_name, options)` | Single-value dropdown (default: date range options) | `admin_filter_select("Date", :date_range)` |
| `admin_filter_toggle(label, param_name)` | Boolean toggle checkbox | `admin_filter_toggle("Paid only", :paid)` |
| `admin_active_filters(keys, clear_path:)` | Badge display of active filters with remove links | `admin_active_filters([:roles, :date_range], clear_path: admin_users_path)` |

All filter helpers auto-submit via `data-action="change->autosubmit#submit"`.

### Wiring filters into an admin index

1. **Model** — include concerns and declare:

```ruby
class User < ApplicationRecord
  include Searchable
  include Filterable
  searchable_by :email_address, :first_name, :last_name
  filterable_by role: :enum, created_at: :date_range
end
```

2. **Controller** — chain search → filter → sort → paginate:

```ruby
sort_state = User.sort_state(params)

@users = User.search(params[:search])
              .filter_by(params)
              .sorted_by(params)
              .page(params[:page]).per(20)

@sort_column = sort_state[:column]
@sort_direction = sort_state[:direction]
```

3. **View** — use `_resource_index` layout with a `_filters` partial:

```erb
<%# app/views/admin/users/_filters.html.erb %>
<%= admin_filter_checkboxes "Role", :roles, User.roles.keys %>
<%= admin_filter_select "Date range", :date_range %>
```

For the full `_resource_index` layout pattern, see `docs/conventions/frontend/admin_ui_patterns.md`.

## Checklist

- [ ] Filters use `Filterable` concern (not inline `WHERE` chains)
- [ ] Complex filters use `:scope` type with a `filter_by_` model scope
- [ ] `filter_by_` scopes always return a relation (never nil)
- [ ] Controllers compose `.filter_by(params).sorted_by(params)` instead of inline `order(...)`
- [ ] Admin filter UI uses `Admin::FilterHelper` methods
- [ ] Filter helpers are in a `_filters.html.erb` partial
