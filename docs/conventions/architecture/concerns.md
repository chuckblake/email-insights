# Concerns


## 1. Always use `ActiveSupport::Concern` with the standard structure

Never use raw `self.included` hooks. Follow this template exactly:

```ruby
module ConcernName
  extend ActiveSupport::Concern

  included do
    # associations, validations, scopes, callbacks, before_actions
  end

  class_methods do
    # class-level methods (optional block)
  end

  # instance methods (public first, then private)
end
```

## 2. Name concerns as traits or domain concepts

| Pattern | When to use | Examples |
|---|---|---|
| Trait name (`-able`, `-ible`) | Cross-cutting behavior, multiple classes include it | `Searchable`, `BackgroundBroadcastable` |
| Domain concept (`Model::Concept`) | Model-specific method cluster, organizes a large model | `User::Data`, `Startup::Matches` |

**Test:** Can you describe the concern in one phrase? If not, the methods don't belong together.

## 3. Every method in a concern must relate to one cohesive concept

```ruby
# GOOD: all methods relate to JSONB data access
# app/models/concerns/user/data.rb
module User::Data
  extend ActiveSupport::Concern

  def profile_data
    data&.dig("profile") || {}
  end

  def update_profile_data(attrs)
    current = profile_data.merge(attrs.stringify_keys)
    update!(data: (data || {}).merge("profile" => current))
  end

  def profile_complete?
    %w[bio location company].all? { |key| profile_data[key].present? }
  end
end
```

```ruby
# BAD: unrelated methods dumped together
module UserHelpers
  extend ActiveSupport::Concern

  def full_name
    "#{first_name} #{last_name}"
  end

  def days_since_signup
    (Date.current - created_at.to_date).to_i
  end

  def active_subscription?
    account&.paid?
  end
end
# "Helpers" is a junk drawer. Split into User::Naming, User::Subscription, or leave on model.
```

## 4. Never create scope-only concerns

Scopes that are unrelated to each other don't become cohesive by moving them into a module.

```ruby
# BAD: just hiding scopes in a file
module UserScopes
  extend ActiveSupport::Concern
  included do
    scope :active, -> { where(active: true) }
    scope :admins, -> { where(role: :admin) }
    scope :recent, -> { order(created_at: :desc) }
  end
end
# Leave these on the model unless they form a cohesive query concept.
```

## 5. Place concern files by scope

| Scope | File path | Module name |
|---|---|---|
| Shared across models | `app/models/concerns/searchable.rb` | `Searchable` |
| Model-specific | `app/models/concerns/user/data.rb` | `User::Data` |
| Controller concern | `app/controllers/concerns/authentication.rb` | `Authentication` |

## 6. Use the "decide before creating" checklist

Before writing a concern, answer all five:

1. Can you name it as a trait or cohesive concept?
2. Are all methods related to that single concept?
3. Does the model "have" this behavior? (User "has" authentication)
4. Does it need `self` (model instance access)? If not, make it a plain class.
5. Is the model still the right home, or should you extract a service?

## 7. When concern logic gets complex, keep the concern thin and delegate to a PORO

```ruby
# Concern stays thin
module Searchable
  extend ActiveSupport::Concern

  def search_index
    SearchIndexBuilder.new(self).build
  end
end

# Complex logic lives in a plain Ruby class
class SearchIndexBuilder
  def initialize(record)
    @record = record
  end

  def build
    # complex indexing logic here
  end
end
```

## 8. Always call concern wrapper methods instead of the underlying job/service

When a concern provides a public API method, callers must use it -- never bypass to the job class directly.

```ruby
# GOOD
user.sync_to_broadcast

# BAD
BroadcastSubscriberSyncJob.perform_later(user.id)
```

## 9. Controller concerns: one lifecycle concept per concern

```ruby
# GOOD: Authentication owns the full session lifecycle
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :current_user, :logged_in?
  end

  class_methods do
    def allow_unauthenticated_access(**) = skip_before_action(:require_authentication, **)
  end

  private
  def require_authentication = resume_session || request_authentication
  def current_user = Current.user
  def logged_in? = Current.session.present?
end
```

---

## Checklist

- [ ] Uses `ActiveSupport::Concern` with `included`/`class_methods` blocks
- [ ] Named as a trait (`Searchable`) or domain concept (`User::Data`)
- [ ] Every method relates to one cohesive concept
- [ ] No scope-only concerns (leave unrelated scopes on the model)
- [ ] File lives in the correct path for its scope
- [ ] Passed the 5-question decision checklist before creation
- [ ] Complex logic delegated to a PORO, concern stays thin
- [ ] Callers use concern wrapper methods, not underlying jobs/services
