# Coding Patterns


## 1. Start simple, add complexity only when needed (YAGNI)

Never build for hypothetical future requirements. Skip versioning methods until there is a history UI. Skip display helpers until building views. Remove premature abstractions nobody calls.

```ruby
# GOOD: solves today's problem
class Article < ApplicationRecord
  def publish!
    update!(published: true, published_at: Time.current)
  end
end
```

```ruby
# BAD: builds for imaginary future
class Article < ApplicationRecord
  def publish!(notify: true, schedule_at: nil, version: nil)
    transaction do
      create_version!(version) if version
      schedule_at ? schedule_publication(schedule_at) : update!(published: true, published_at: Time.current)
      notify_subscribers if notify
    end
  end
  # None of these features are requested yet.
end
```

## 2. Use Ruby-idiomatic boolean naming: `noun?` not `has_noun?`

```ruby
# GOOD
def profile? = profiles.exists?
def cached_content? = cached_contents.exists?

# BAD
def has_profile? = profiles.exists?
def has_cached_content? = cached_contents.exists?
```

## 3. Encapsulate external API calls in models or services, never in controllers

The model method wraps the API call, rescues errors into `errors.add`, and returns `true`/`false`. The controller uses standard `if/else`.

```ruby
# GOOD: model wraps API, controller stays clean
# app/models/stripe_coupon.rb
class StripeCoupon < ApplicationRecord
  def create_on_stripe!
    coupon = Stripe::Coupon.create(stripe_coupon_params)
    self.stripe_coupon_id = coupon.id
    save!
  rescue Stripe::StripeError => e
    Rails.logger.error "Stripe coupon creation failed: #{e.message}"
    errors.add(:base, e.message)
    false
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.error "Local save failed (coupon: #{stripe_coupon_id}): #{e.message}"
    Stripe::Coupon.delete(stripe_coupon_id)
    false
  end
end

# app/controllers/admin/stripe_coupons_controller.rb
def create
  @coupon = StripeCoupon.new(coupon_params)
  if @coupon.create_on_stripe!
    redirect_to admin_stripe_coupons_path, notice: "Created."
  else
    render :new, status: :unprocessable_content
  end
end
```

```ruby
# BAD: controller calls Stripe directly with begin/rescue
def create
  @coupon = StripeCoupon.new(coupon_params)
  begin
    stripe_coupon = Stripe::Coupon.create(name: @coupon.name, percent_off: @coupon.percent_off)
    @coupon.stripe_coupon_id = stripe_coupon.id
    @coupon.save!
    redirect_to admin_stripe_coupons_path
  rescue Stripe::StripeError => e
    @coupon.errors.add(:base, e.message)
    render :new, status: :unprocessable_content
  end
end
```

## 4. Never use begin/rescue in controllers

Use the standard ActiveRecord `if model.do_thing` / `else render :new` pattern. The model/service handles exceptions internally and surfaces errors via `errors.full_messages`.

## 5. Use these namespace conventions

| Namespace | Purpose | Inherits from |
|---|---|---|
| `Admin::` | Admin controllers under `/admin` | `Admin::BaseController` |
| `Ai::` | AI/LLM service layer | -- |
| `AppDemo::` | Demo feature controllers | `ApplicationController` |
| `User::`, `Account::` | Model-specific concerns | -- |

Admin controllers always use `authenticate_admin!` as a `before_action`.

## 6. Use `BackgroundBroadcastable` for Turbo Stream broadcasting from jobs

```ruby
# In a background job
include BackgroundBroadcastable

def perform(resource_id)
  resource = Resource.find(resource_id)
  broadcast_replace(
    "resource_#{resource.id}_stream",
    target: "resource_#{resource.id}",
    partial: "resources/show",
    locals: { resource: resource }
  )
end
```

Available helpers: `broadcast_replace`, `broadcast_append`, `broadcast_remove`, `broadcast_redirect`, `broadcast_flash`.

## 7. Use `Datable` for JSONB column access

Store profile/config data in a JSONB column (`data`, `metadata`, `settings`, etc.) and use the `Datable` concern for declarative accessors:

```ruby
class Event < ApplicationRecord
  include Datable
  data_column :data

  json_data_accessors(
    tags: { default: [] },
    score: { default: 0 }
  )
end
```

See `docs/conventions/data_layer/jsonb_data_accessors.md` for the full API, defaults, nested data patterns, and when to use `store_accessor` instead.

## 8. Configure generators to skip unnecessary files

```ruby
config.generators do |g|
  g.test_framework :rspec,
    fixtures: true, view_specs: false, helper_specs: false,
    routing_specs: false, controller_specs: false, request_specs: true
end
```

## 9. Write behavior-focused tests with essential coverage only

- System specs: Cuprite (headless Chrome)
- External APIs: VCR cassettes
- Never write helper specs or view specs
- Prefer request specs over controller specs
- Skip performance and edge case tests unless explicitly asked

---

## Checklist

- [ ] No code for features not yet requested (YAGNI)
- [ ] Boolean methods use `noun?` pattern, not `has_noun?`
- [ ] External API calls encapsulated in models/services, not controllers
- [ ] No `begin/rescue` in controllers -- use `if model.method` / `else render`
- [ ] Correct namespace used (`Admin::`, `Ai::`, model-specific concerns)
- [ ] Turbo broadcasting from jobs uses `BackgroundBroadcastable`
- [ ] JSONB columns use `Datable` with `data_column` and `json_data_accessors`
- [ ] Tests are behavior-focused: request specs, system specs, VCR for APIs
