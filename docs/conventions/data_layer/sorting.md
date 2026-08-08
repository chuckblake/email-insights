# Sorting

## Use `Sortable` for declarative sorting — never inline ORDER BY allowlists in controllers

```ruby
class User < ApplicationRecord
  include Sortable

  sortable_by :id, :email_address, :created_at,
    account_name: { join: :account, column: :name },
    default: { column: :created_at, direction: :desc }
end
```

Controllers should compose the full query chain through model concerns:

```ruby
sort_state = User.sort_state(params)

@users = User.search(params[:search])
             .filter_by(params)
             .sorted_by(params)
             .page(params[:page]).per(20)

@sort_column = sort_state[:column]
@sort_direction = sort_state[:direction]
```

## Sort declaration types

| Type | Declaration | Behavior |
|---|---|---|
| Same-table column | `:created_at` | Orders by `users.created_at` |
| Association column | `account_name: { join: :account, column: :name }` | `LEFT JOIN accounts` then order by `accounts.name` |
| Custom scope | `users_count: :scope` | Delegates to `sort_by_users_count(direction)` |

## Complex sorts must stay DB-backed

Never sort with Ruby instance methods after loading records. That breaks pagination and scales poorly.

For aggregate, computed, or collection-backed sorts, declare `:scope` and implement a relation-returning scope on the model:

```ruby
class Account < ApplicationRecord
  include Sortable

  sortable_by :id, :name, users_count: :scope,
    default: { column: :created_at, direction: :desc }

  scope :sort_by_users_count, ->(direction) {
    users = User.arel_table

    left_joins(:users)
      .group(arel_table[:id])
      .reorder(users[:id].count.public_send(Sortable.arel_direction(direction)))
  }
end
```

The concern sanitizes direction before it reaches the scope. If you need raw SQL for a specialized case, use the sanitized helper `Sortable.sql_direction(direction)` rather than interpolating params directly.

## Safety rules

- Declare only real model columns or validated association columns
- Keep using the built-in `sort` and `direction` params contract
- Let the concern sanitize invalid columns and directions back to the declared default
- Never build `ORDER BY "#{params[:sort]} #{params[:direction]}"` directly

## Checklist

- [ ] Model declares `sortable_by`
- [ ] Controller uses `.sorted_by(params)` instead of inline `order(...)`
- [ ] Controller assigns `@sort_column` and `@sort_direction` from `.sort_state(params)`
- [ ] Complex sorts use `:scope` and return a relation
- [ ] No raw param interpolation into SQL
