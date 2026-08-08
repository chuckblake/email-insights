# ActiveRecord Patterns


## Always order model sections in this sequence

1. Constants / includes, 2. Associations, 3. Enums, 4. Normalizations, 5. Validations, 6. Scopes, 7. Callbacks, 8. Class methods, 9. Instance methods, 10. Private

```ruby
# GOOD
class User < ApplicationRecord
  ROLES = %w[user admin].freeze
  include Searchable
  belongs_to :account
  has_many :sessions, dependent: :destroy
  enum :role, { user: 1, admin: 2 }
  normalizes :email_address, with: -> { _1.strip.downcase }
  validates :email_address, presence: true, uniqueness: true
  scope :active, -> { where(active: true) }
  before_validation :set_defaults, on: :create
  def name = "#{first_name} #{last_name}"
  private
  def set_defaults; end
end
```

```ruby
# BAD — jumbled order (AI commonly generates this)
class User < ApplicationRecord
  def name = "#{first_name} #{last_name}"  # method before associations
  validates :email_address, presence: true  # validation before association
  belongs_to :account
  has_many :sessions                        # missing dependent:
end
```

## Always specify `dependent:` on `has_many` and `has_one`

`:destroy` (child has callbacks), `:nullify` (child survives), `:restrict_with_error` (block deletion).

```ruby
# BAD — orphaned records when parent deleted
has_many :sessions
```

## Use callbacks only for data normalization — never side effects

```ruby
# GOOD — preparing the record's own data
before_create { self.ip_address = Current.ip_address }

# BAD — side effects belong in controller/service
after_create :send_welcome_email
after_save :sync_to_stripe
```

## Use `exists?` for existence checks — never `present?` or `any?` on relations

```ruby
# GOOD — SELECT 1 ... LIMIT 1
User.where(role: :admin).exists?

# BAD — loads all records into memory
connected_services.present?
```

## Use `find_each` for batch processing, parameterize all SQL

```ruby
# GOOD
User.where(active: true).find_each { |u| u.sync! }
where("email = ?", params[:email])

# BAD
User.all.each { |u| u.sync! }          # loads entire table
where("email = '#{params[:email]}'")    # SQL injection
```

## Scopes must always return a relation — never `nil`

```ruby
# GOOD                                             # BAD — nil breaks chaining
scope :recent, -> { order(created_at: :desc) }     scope :recent, -> { order(created_at: :desc) if cond }
```

## Use `prefix: true` on enums when values could collide

```ruby
enum :role, { user: 1, admin: 2 }                              # OK — unambiguous
enum :status, { active: 0, archived: 1 }, prefix: true         # USE PREFIX — "active?" collides
```

## Prefer `normalizes` over `before_validation` for simple transforms

```ruby
# GOOD — runs on assignment, not just before validation
normalizes :email_address, with: -> { _1.strip.downcase }

# ACCEPTABLE but older style
before_validation :downcase_email
```

## Use integer PKs — add `global_uuid` column for external identifiers

Never use UUID primary keys. For external-facing IDs, add a `:uuid` column with a DB default.

```ruby
# GOOD — DB generates UUID automatically, no callback needed
add_column :users, :global_uuid, :uuid, default: "gen_random_uuid()", null: false
add_index :users, :global_uuid, unique: true

# BAD — UUID as primary key (slower joins, larger indexes)
create_table :users, id: :uuid do |t| ...
```

## Use two-step migrations for NOT NULL columns on populated tables

Step 1: add nullable. Deploy + backfill. Step 2: add NOT NULL constraint. Deploy.

```ruby
# GOOD                                        # BAD
add_column :users, :timezone, :string          add_column :users, :timezone, :string, null: false
# then later:                                  # fails if table has rows
change_column_null :users, :timezone, false
```

## Use `Searchable` and `Filterable` concerns for index pages

`Searchable` provides fuzzy text search across columns and associations. `Filterable` provides declarative filtering by enum, boolean, array, date range, or custom scope. Chain them in controllers: `.search().filter_by().order().page()`.

See `docs/conventions/data_layer/searching.md` and `docs/conventions/data_layer/filtering.md` for full details.

## Always add indexes for FKs, unique constraints, and query patterns

| Scenario | Index type |
|---|---|
| Email, UUID, provider+uid | `unique: true` |
| Columns queried together | Composite: `[:account_id, :status]` |
| JSONB columns with `@>`, `?` queries | GIN index |

## Do not add foreign key constraints — use application-layer integrity

Exception: `foreign_key: true` on `t.references` during initial table creation is acceptable.

---

## Checklist

- [ ] Model sections in canonical order (constants, includes, associations, enums, normalizations, validations, scopes, callbacks, methods, private)
- [ ] Every `has_many`/`has_one` has `dependent:` option
- [ ] Callbacks only normalize data -- no emails, jobs, or API calls
- [ ] `exists?` for existence checks, `find_each` for batch iteration
- [ ] No string interpolation in SQL
- [ ] Scopes always return a relation, enums use `prefix:` when values collide
- [ ] `normalizes` for simple transforms, not `before_validation`
- [ ] Integer PKs + `global_uuid` column for external IDs
- [ ] NOT NULL on populated tables via two-step migration
- [ ] Indexes on FKs, unique constraints, query patterns; no DB-level FK constraints
