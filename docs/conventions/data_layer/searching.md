# Searching

## Use `Searchable` concern for fuzzy text search — never inline ILIKE in controllers

```ruby
class User < ApplicationRecord
  include Searchable
  searchable_by :email_address, :first_name, :last_name
end

# Same-table columns
User.search("jane")  # ILIKE across all declared columns
User.search(nil)     # returns all (no-op)
```

Association columns are supported — join is resolved via reflection:

```ruby
class Payment < ApplicationRecord
  include Searchable
  searchable_by :description, account: :name
end

Payment.search("acme")  # searches payments.description OR accounts.name
```

## Always chain search → filter → sort → paginate in controllers

```ruby
sort_state = User.sort_state(params)

@users = User.search(params[:search])
              .filter_by(params)
              .sorted_by(params)
              .page(params[:page]).per(20)

@sort_column = sort_state[:column]
@sort_direction = sort_state[:direction]
```

Each step is a no-op when its params are blank, so the chain is always safe. For filtering, see `docs/conventions/data_layer/filtering.md`. For sort declarations and custom sort scopes, see `docs/conventions/data_layer/sorting.md`.

## Use Kaminari for pagination — never hand-build LIMIT/OFFSET

```ruby
# Controller
@records = Model.order(...).page(params[:page]).per(20)

# Override default per-page in the model
class Document < ApplicationRecord
  paginates_per 50
end
```

Global defaults in `config/initializers/kaminari_config.rb`: `default_per_page: 25`, `max_per_page: 100`, `window: 2`.

For pagination view rendering (themes, `page_entries_info`, turbo frame placement), see `docs/conventions/frontend/pagination.md`.

## Checklist

- [ ] Search uses `Searchable` concern (not inline `WHERE ... ILIKE`)
- [ ] Controller chains `.search().filter_by().sorted_by().page()`
- [ ] Kaminari for pagination (not hand-built LIMIT/OFFSET)
