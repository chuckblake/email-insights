# Initializers and Config


## Use `credentials.dig`, never `ENV`, for API keys

All third-party API keys come from `Rails.application.credentials.dig(...)`. The only exception is `config/initializers/ruby_llm.rb`, which falls back to ENV for local dev convenience.

```ruby
# Good: config/initializers/stripe.rb
Stripe.api_key = Rails.application.credentials.dig(:stripe, :api_key)
```

```ruby
# Bad: ENV vars for secrets
Stripe.api_key = ENV["STRIPE_API_KEY"]
```

## One service per initializer file

Never combine multiple services in one file. One service = one file in `config/initializers/`.

```ruby
# Bad: two services in one file
Stripe.api_key = ENV["STRIPE_API_KEY"]
Sentry.init { |c| c.dsn = ENV["SENTRY_DSN"] }
```

| Initializer | Configures |
|-------------|-----------|
| `stripe.rb` | `Stripe.api_key` |
| `sentry.rb` | `Sentry.init` (production/staging only) |
| `posthog.rb` | `POSTHOG_CLIENT` constant |
| `omniauth.rb` | OAuth providers |
| `ruby_llm.rb` | LLM API keys |
| `solid_queue.rb` | Staging queue-name prefix (queues/cron live in config/queue.yml + recurring.yml) |
| `mission_control_jobs.rb` | Jobs dashboard auth wiring |
| `app_demo.rb` | Demo feature flag |
| `error_context.rb` | `Rails.error` middleware adding `user_id`/`true_user_id`/`account_id` to error reports (flows into Sentry) |

## Guard environment at the top of the file

Initializers that only run in certain environments put the guard on the first line, not buried inside.

```ruby
# Good: config/initializers/sentry.rb
if Rails.env.production? || Rails.env.staging?
  Sentry.init do |config|
    config.dsn = Rails.application.credentials.dig(:sentry, :dsn)
    config.traces_sample_rate = 0.1
  end
end
```

## Use `Rails.application.configure` only for `config.*` settings

Use `Rails.application.configure` when setting `config.*` values. Use bare Ruby for direct service configuration.

```ruby
# Good: config values use configure block
Rails.application.configure do
  config.active_job.queue_name_prefix = "staging" if Rails.env.staging?
end
```

```ruby
# Good: direct service config uses bare Ruby
Stripe.api_key = Rails.application.credentials.dig(:stripe, :api_key)
```

## Use `to_prepare` for reloadable class references, `after_initialize` for one-time patches

| Callback | When to use | Example |
|----------|------------|---------|
| `to_prepare` | References app classes that reload in dev | `turbo_streams_rendering.rb` -- helper inclusions |
| `after_initialize` | One-time framework patches | `active_storage_errors.rb` -- rescue_from on framework controllers |

```ruby
# Good: to_prepare for reloadable helpers
Rails.application.config.to_prepare do
  ApplicationController.helper Admin::IconsHelper
end
```

```ruby
# Good: after_initialize for framework patches
Rails.application.config.after_initialize do
  ActiveStorage::Blobs::RedirectController.rescue_from(
    ActiveStorage::FileNotFoundError
  ) { |e| head :not_found }
end
```

## Degrade gracefully when credentials are missing

The app must boot without every service configured. Return `nil` if credentials are absent; use `rescue LoadError` for opt-in gems.

```ruby
# Good: POSTHOG_CLIENT is nil if no key -- callers use &.capture
POSTHOG_CLIENT = if Rails.application.credentials.dig(:posthog, :api_key).present?
  PostHog::Client.new(
    api_key: Rails.application.credentials.dig(:posthog, :api_key),
    host: "https://us.i.posthog.com"
  )
end
```

## Never put runtime-dependent checks in initializers

Initializers run at boot. Anything that queries the database or varies per request belongs in controllers or helpers.

```ruby
# Bad: queries DB at boot time
Rails.application.config.show_premium = User.where(premium: true).any?
```

```ruby
# Good: boot-time flag based on environment
Rails.application.config.app_demo_enabled =
  Rails.env.development? || Rails.env.test? || ENV["APP_DEMO_ENABLED"].present?
```

## Do not create initializers for these

Database config (`database.yml`), per-environment settings (`config/environments/*.rb`), routes (`routes.rb`), asset pipeline settings, or per-request feature flags (use runtime checks instead).

---

## Checklist

- [ ] API keys use `credentials.dig(...)`, not `ENV` (except `ruby_llm.rb`)
- [ ] Each initializer configures exactly one service
- [ ] Environment guards appear at the top of the file
- [ ] `Rails.application.configure` used only for `config.*` settings
- [ ] `to_prepare` for reloadable class refs; `after_initialize` for framework patches
- [ ] Missing credentials degrade gracefully (nil or rescue LoadError)
- [ ] No database queries or per-request logic in initializers
- [ ] Every initializer starts with `# frozen_string_literal: true`
