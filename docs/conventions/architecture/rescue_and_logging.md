# Rescue and Logging


## 1. Never rescue unless explicitly told to

Allow failures to raise. Handle errors at service boundaries, not scattered throughout the codebase. If you are unsure whether to rescue, don't.

```ruby
# GOOD: no rescue, let it raise
def process_webhook(payload)
  event = parse_event(payload)
  handle_event(event)
end
```

```ruby
# BAD: unnecessary rescue that swallows the error
def process_webhook(payload)
  begin
    event = parse_event(payload)
    handle_event(event)
  rescue => e
    Rails.logger.error e.message
    # caller never knows it failed
  end
end
```

## 2. Choose the right rescue pattern by context

| Context | Pattern | Example |
|---|---|---|
| Background jobs, rake tasks, service internals | Log + re-raise | `raise e` after logging |
| Model methods wrapping external APIs (called from controller forms) | Log + `errors.add` + return `false` | Controller uses `if/else` |
| Controllers | No rescue at all | Use `if model.method` / `else render` |
| Anywhere you weren't told to rescue | Don't rescue | Let it propagate |

## 3. In background jobs and services: log with context, then re-raise

Every rescue in a job or service must log identifying context AND re-raise so the job framework can retry or report.

```ruby
# GOOD
rescue => e
  Rails.logger.error "Profile generation failed for company #{company_id}: #{e.message}"
  broadcast_error(company, e.message)
  raise e
```

```ruby
# BAD: swallows the error
rescue => e
  Rails.logger.error e.message
end
```

## 4. In model API methods: log, add to errors, return false

When a model method wraps an external API and is called from a controller form flow, use this exact pattern:

```ruby
# GOOD: full pattern
def create_on_stripe!
  coupon = Stripe::Coupon.create(stripe_coupon_params)
  self.stripe_coupon_id = coupon.id
  save!
rescue Stripe::StripeError => e
  Rails.logger.error "Stripe coupon creation failed: #{e.message}"
  errors.add(:base, e.message)
  false
rescue ActiveRecord::RecordInvalid => e
  Rails.logger.error "Local save failed after Stripe (coupon: #{stripe_coupon_id}): #{e.message}"
  Stripe::Coupon.delete(stripe_coupon_id)  # rollback remote resource
  false
end
```

The controller then uses the standard pattern:

```ruby
if @coupon.create_on_stripe!
  redirect_to admin_stripe_coupons_path, notice: "Created."
else
  render :new, status: :unprocessable_content
end
```

## 5. Never silently swallow errors -- every rescue must log

```ruby
# BAD: rescue with no logging
rescue Stripe::StripeError => e
  errors.add(:base, e.message)
  false
```

```ruby
# GOOD: always log with identifying context
rescue Stripe::StripeError => e
  Rails.logger.error "Stripe activation failed (#{stripe_coupon_id}): #{e.message}"
  errors.add(:base, e.message)
  false
```

## 6. Roll back remote resources on partial success

When an external API call succeeds but a subsequent local operation fails, the rescue block must clean up the remote resource.

```ruby
rescue ActiveRecord::RecordInvalid => e
  Rails.logger.error "Local save failed after Stripe creation (coupon: #{stripe_coupon_id}): #{e.message}"
  Stripe::Coupon.delete(stripe_coupon_id)
  false
end
```

## 7. Never use puts for logging -- always use Rails.logger

```ruby
# GOOD
Rails.logger.info "Processing record #{record.id}"
Rails.logger.error "Stripe coupon activation failed (#{stripe_coupon_id}): #{e.message}"

# BAD
puts "Processing record #{record.id}"
puts "Error: #{e.message}"
```

---

## Checklist

- [ ] No rescue blocks unless explicitly required by the situation
- [ ] Background jobs/services: log with context + re-raise
- [ ] Model API methods: log + `errors.add(:base, msg)` + return `false`
- [ ] Controllers: no rescue at all -- use `if/else` on model method result
- [ ] Every rescue block includes `Rails.logger.error` with identifying context
- [ ] Partial success (API ok, local fail) rolls back the remote resource
- [ ] No `puts` anywhere -- use `Rails.logger`
