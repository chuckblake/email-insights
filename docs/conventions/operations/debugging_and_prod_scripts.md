# Debugging and Production Scripts


## Use `bin/prod-exec` for production one-off scripts

Pipe Ruby code via stdin. The script is base64-encoded locally, sent over SSH, decoded in the Docker container, and piped to `rails runner`. No files committed, no deploy needed.

```sh
# Good: one-liner
bin/prod-exec <<< 'puts User.count'

# Good: multi-line heredoc
bin/prod-exec <<'RUBY'
User.where(status: "pending").find_each do |user|
  puts "Processing #{user.name}..."
  user.do_something!
end
RUBY

# Good: from a temp file
bin/prod-exec < /tmp/my_script.rb
```

## Always make production scripts idempotent

Design scripts so running them twice produces the same result. Use conditional updates, not blind increments.

```ruby
# Bad: running twice gives double credits
User.find_each { |u| u.increment!(:credits, 100) }
```

```ruby
# Good: idempotent -- only affects users with zero credits
User.where(credits: 0).find_each do |u|
  u.update!(credits: 100)
  puts "Credited #{u.email_address}"
end
```

## Use `find_each` and print progress for large datasets

Never use `.each` on unbounded queries in production scripts. Always print progress so you can monitor execution.

```ruby
# Bad: loads all records into memory, no progress output
User.all.each { |u| u.update!(status: "active") }
```

```ruby
# Good: batched, with progress
User.where(status: "pending").find_each do |u|
  u.update!(status: "active")
  puts "Updated #{u.email_address}"
end
```

## Test API params in `rails runner` before building integrations

API gems change param names between versions. Documentation and AI training data lag behind. Call the real API in a runner script first, then build the service object.

```sh
# Good: verify Stripe param format before writing StripeService
bin/rails runner "
  c = Stripe::Coupon.create(
    duration: 'once', name: 'Test', percent_off: 25.0
  )
  puts 'Coupon: ' + c.id
  Stripe::Coupon.delete(c.id)
"
```

```ruby
# Bad: build full service from docs, discover wrong params at runtime
class StripeService
  def create_promo(code, discount)
    # Params copied from docs -- may not match gem version
    Stripe::PromotionCode.create(
      promotion: { type: "coupon", coupon: discount }
    )
  end
end
```

| Applies to | Example gems |
|------------|-------------|
| Payment APIs | `stripe` |
| AI/LLM APIs | `anthropic`, `ruby_llm` |
| Any HTTP-wrapping gem | `posthog-ruby`, `omniauth` providers |

## Use `agent-browser` for visual debugging

When debugging UI issues, Turbo/Stimulus interactions, or image/asset loading, use `agent-browser` against the dev tunnel.

```sh
agent-browser set credentials username password  # once per session
agent-browser open "https://dev.emailinsights.com/admin/users/1"
agent-browser snapshot -i          # inspect DOM state
agent-browser screenshot /tmp/debug.png
agent-browser click @e1            # interact with elements
agent-browser close
```

The dev tunnel exposes `localhost:3000` at `https://dev.emailinsights.com` with Basic Auth. Requires `bin/dev` running locally.

---

## Checklist

- [ ] Production scripts piped through `bin/prod-exec` (not SSH + manual commands)
- [ ] Scripts are idempotent (safe to run twice)
- [ ] Large datasets use `find_each` with progress output
- [ ] API params verified in `rails runner` before building service objects
- [ ] Scripts tested locally via `rails runner` before running on production
- [ ] Visual debugging uses `agent-browser` against the dev tunnel
