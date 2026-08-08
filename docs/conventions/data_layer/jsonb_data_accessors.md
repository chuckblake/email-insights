# JSONB Data Accessors


## Use `Datable` for declarative JSONB column access

`Datable` is the primary pattern for JSONB columns. It provides a declarative API that generates getter/setter methods with optional defaults.

```ruby
# GOOD — declarative, handles defaults, column-name agnostic
class Event < ApplicationRecord
  include Datable
  data_column :data

  # Simple keys (no defaults)
  json_data_accessors :title, :description

  # Keys with defaults
  json_data_accessors(
    tags: { default: [] },
    score: { default: 0 },
    metadata: { default: {} },
    published: { default: false }
  )
end

# Usage
event.title                  # => nil (no default)
event.tags                   # => [] (default kicks in when nil)
event.score                  # => 0
event.title = "New Event"    # setter
event.tags = ["ruby"]        # setter
```

```ruby
# BAD — hand-written accessors for every key
class Event < ApplicationRecord
  def title = data["title"]
  def tags = data["tags"] || []
  def score = data["score"] || 0
end
```

### `data_column` declares which JSONB column to use

Any JSONB column name works — `data`, `metadata`, `settings`, `config`:

```ruby
class User < ApplicationRecord
  include Datable
  data_column :metadata

  json_data_accessors(
    timezone: { default: "UTC" },
    locale: { default: "en" }
  )
end
```

### Low-level API: `data_get`, `data_set`, `data_keys`

`data_column` also defines three instance methods for direct access:

```ruby
record.data_get(:score)          # => reads from the JSONB column
record.data_set(:score, 85)      # => merges into the JSONB column
record.data_keys                 # => ["score", "tags", ...]
```

Use these when building convenience methods that go beyond simple get/set:

```ruby
class TopMatchCandidateSet < ApplicationRecord
  include Datable
  data_column :data

  json_data_accessors(
    candidates: { default: [] },
    generated_at: { default: nil },
    candidate_count: { default: 0 }
  )

  # Convenience method built on top of the accessor
  def vc_ids = candidates.map { |c| c["vc_id"] }
end
```

## Use endless methods for computed or nested accessors

`Datable` handles flat key access. For computed values, nested `dig` paths, or derived data, use endless methods:

```ruby
class UserProfile < ApplicationRecord
  include Datable
  data_column :data

  json_data_accessors :bio, :location

  # Nested data — use dig
  def company_name = data.dig("company", "name")
  def website = data.dig("company", "website")
  def stage = data.dig("funding", "stage") || "Unknown"

  # Computed — derived from accessor values
  def complete? = [bio, location, company_name].all?(&:present?)
end
```

## Use `dig` for nested JSONB data

```ruby
# GOOD
def company_name = data.dig("company", "name")
def website = data.dig("company", "website")
```

```ruby
# BAD — raises NoMethodError if intermediate key is missing
def company_name = data["company"]["name"]
```

## Never expose raw hash access to callers

Callers use `record.score`, never `record.data["score"]`.

```ruby
# BAD — caller coupled to internal JSONB structure
event.data["score"]
event.data["tags"]
```

## Legacy alternative: `store_accessor`

`store_accessor` is a Rails built-in that provides getter/setter methods with dirty-tracking (`*_changed?`, `*_was`). Use it only when you need ActiveModel dirty-tracking on JSONB keys. It does not support defaults.

```ruby
# Only when dirty-tracking is required
store_accessor :settings, :timezone, :locale, :theme

user.timezone = "America/New_York"
user.timezone_changed?  # => true (dirty-tracking)
```

For all other cases, prefer `Datable`.

## When to use accessors vs direct hash access

| Scenario | Approach |
|---|---|
| Data displayed in views | Always use accessor methods |
| Data used in business logic | Always use accessor methods |
| Nested data requiring `dig` | Always use accessor methods |
| One-off admin console debugging | Direct `data["key"]` is fine |
| Internal service that owns the data | Direct access is fine |

---

## Checklist

- [ ] Model includes `Datable` and declares `data_column`
- [ ] Flat keys use `json_data_accessors` with defaults where appropriate
- [ ] Nested data uses `dig`, not chained `[]` access
- [ ] Computed/derived values use endless methods on top of accessors
- [ ] Views never reference `.data[`, `.data.dig(`, or `.data&.[]`
- [ ] `store_accessor` used only when dirty-tracking is required
