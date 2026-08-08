# State Records


## Use a dedicated state record model for business state — not a boolean column

When stakeholders would ask "who closed this?" or "when was it archived?", model the state as a separate record. The record's existence means the state is active. Destroying it exits the state.

| Question | If yes -> state record | If no -> boolean is fine |
|---|---|---|
| Would someone ask "who changed this?" | State record | Boolean |
| Is there a reason/note for the change? | State record | Boolean |
| Is this a deliberate business action? | State record | Boolean |
| Is it set by an automated process only? | Boolean | -- |

## Implement state records with `has_one`, a unique index, and create/destroy semantics

```ruby
# GOOD — full state record pattern
# Migration
create_table :closures do |t|
  t.references :ticket, null: false
  t.references :closer, null: false, foreign_key: { to_table: :users }
  t.text :reason
  t.timestamps
end
add_index :closures, :ticket_id, unique: true

# State record model
class Closure < ApplicationRecord
  belongs_to :ticket
  belongs_to :closer, class_name: "User"
  validates :ticket_id, uniqueness: true
end

# Parent model
class Ticket < ApplicationRecord
  has_one :closure, dependent: :destroy

  scope :open,   -> { where.missing(:closure) }
  scope :closed, -> { joins(:closure) }

  def closed? = closure.present?
  def open?   = !closed?

  def close!(user:, reason: nil)
    create_closure!(closer: user, reason: reason)
  end

  def reopen! = closure&.destroy!
end
```

```ruby
# BAD — boolean column loses who/when/why
class Ticket < ApplicationRecord
  def close!
    update!(is_closed: true)
    # Who closed it? When exactly? Why? No audit trail.
  end
end
```

## Always provide both positive and negative predicates and scopes

Use `where.missing(:association)` for negative scopes (generates LEFT OUTER JOIN ... WHERE IS NULL).

```ruby
# GOOD                                          # BAD — only one direction
def closed? = closure.present?                   def closed? = closure.present?
def open?   = !closed?                           # no open? — callers must negate
scope :open,   -> { where.missing(:closure) }
scope :closed, -> { joins(:closure) }
```

## Destroy the state record to exit a state — never soft-delete

```ruby
ticket.reopen!  # calls closure&.destroy!

# BAD — stale record lingers
closure.update!(reverted_at: Time.current)
```

## Use separate state record models for independent states on one parent

```ruby
# GOOD — Article can be published AND archived independently
class Article < ApplicationRecord
  has_one :publication, dependent: :destroy
  has_one :archival, dependent: :destroy

  scope :published,   -> { joins(:publication) }
  scope :unpublished, -> { where.missing(:publication) }
  scope :archived,    -> { joins(:archival) }
  scope :active,      -> { where.missing(:archival) }

  def publish!(user:) = create_publication!(publisher: user)
  def archive!(user:, reason: nil)
    create_archival!(archiver: user, reason: reason)
  end
  def unarchive! = archival&.destroy!
end
```

## Booleans are fine for technical/system flags

```ruby
# GOOD — automated process flags, no one asks "who set this?"
class EmailNotification < ApplicationRecord
  scope :pending, -> { where(processed: false) }
  scope :sent,    -> { where(processed: true) }
end
```

```ruby
# BAD — business state as booleans (someone WILL ask "who cancelled?")
class Order < ApplicationRecord
  # is_cancelled, is_refunded, is_shipped — all should be state records
end
```

---

## Checklist

- [ ] Business state modeled as a separate record (not a boolean column)
- [ ] State record table has a unique index on the parent foreign key
- [ ] State record captures `belongs_to :actor` (closer, publisher, archiver, etc.)
- [ ] Parent model has both positive and negative predicates (`closed?`/`open?`)
- [ ] Parent model has both positive and negative scopes (`closed`/`open`)
- [ ] Negative scopes use `where.missing(:association)`
- [ ] State entered via `create_<association>!`, exited via `<association>&.destroy!`
- [ ] No `reverted_at` or soft-delete on state records
- [ ] Technical flags (`processed`, `synced`, `cached`) use booleans
