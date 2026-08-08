# Analytics Tracking


## Use `track_event_on_redirect` for events that fire after a redirect

Events queue in the session and fire on the next page load via `render_pending_analytics` in the layout.

```ruby
# GOOD: track after redirect in a controller action
track_event_on_redirect(:report_generated,
  account_id: @account.id, account_name: @account.name)
redirect_to reports_path
```

```ruby
# GOOD: identify user after login
identify_user_on_redirect(user)
redirect_to root_path
```

```ruby
# GOOD: reset analytics session on logout
reset_analytics_on_redirect
redirect_to root_path
```

## Use `turbo_stream_action_tag(:analytics_track)` for events during Turbo Stream responses

No page reload happens, so session-based tracking won't fire.

```ruby
# GOOD: track event in a Turbo Stream response
render turbo_stream: [
  turbo_stream.replace("some-target", partial: "some/partial"),
  helpers.turbo_stream_action_tag(:analytics_track,
    event: "email_submit",
    properties: { account_id: @account.id }.to_json
  )
]
```

| Action | Purpose | Params |
|--------|---------|--------|
| `analytics_track` | Track event | `event:`, `properties:`, optional `dedupe_key:` |
| `analytics_identify` | Identify user | `distinct_id:`, `properties:` |
| `analytics_reset` | Clear session | None |

## Use `dedupe_key` for events that must not fire twice (purchases, conversions)

Uses sessionStorage to prevent duplicate tracking on page refresh.

```ruby
# GOOD: purchase event won't double-fire on refresh
turbo_stream_action_tag(:analytics_track,
  event: "purchase",
  dedupe_key: @payment.stripe_checkout_session_id,
  properties: { amount: @payment.amount_cents }.to_json
)
```

```ruby
# BAD: no dedupe — page refresh sends duplicate purchase event
turbo_stream_action_tag(:analytics_track,
  event: "purchase",
  properties: { amount: @payment.amount_cents }.to_json
)
```

## Always render `render_pending_analytics` at the end of `<body>`, never in `<head>`

When `<turbo-stream>` elements are in `<head>`, the browser parses them before JS modules load, so custom actions like `analytics_track` fail silently.

```erb
<%# GOOD: at the end of <body> in the layout %>
<body>
  <%= yield %>
  <%= render_pending_analytics %>
</body>
```

```erb
<%# BAD: in <head> — custom Turbo Stream actions not registered yet %>
<head>
  <%= render_pending_analytics %>
</head>
```

For Turbo Stream responses (not initial HTML), placement does not matter since JS is already loaded.

## Use `track_server_event` for critical events that must not be blocked

Server-side tracking via `PosthogTracking` concern is reliable and cannot be blocked by ad blockers.

```ruby
# GOOD: server-side in controllers with current_user
track_server_event("account_created", account_id: @account.id)

# GOOD: server-side in webhooks/jobs with a known user
track_server_event_for(user, "purchase", amount: 100, **attribution_data)
```

**Server-side events** (via `PosthogTracking`):

| Event | Trigger | Key Properties |
|-------|---------|----------------|
| `account_created` | Account record created | `account_id`, UTM params |
| `onboarding_completed` | Onboarding finishes | `account_id`, `step_count` |
| `purchase` | Stripe webhook | `value`, `currency`, `transaction_id`, UTM params |

**Client-side events** (via Turbo Stream actions, forwarded to GTM/GA4):

| Event | Trigger | Key Properties |
|-------|---------|----------------|
| `email_submit` | Email captured (Turbo Stream) | `account_id`, `email` |
| `report_generated` | Click "Generate Report" (redirect) | `account_id` |
| `purchase` | Payment success page | `value`, `currency`, `transaction_id` |

Note: `track_server_event` auto-includes UTM attribution from cookies. For webhooks, pass attribution explicitly: `**payment.attribution_data.symbolize_keys`. Client-side events do NOT need manual UTMs -- PostHog JS captures them automatically.

## Key files

- `app/controllers/concerns/analytics_tracking.rb` -- Client-side event queuing
- `app/controllers/concerns/posthog_tracking.rb` -- Server-side PostHog tracking
- `app/helpers/analytics_helper.rb` -- `render_pending_analytics` view helper
- `app/javascript/custom_turbo_stream_actions.js` -- Client-side Turbo Stream actions
- `config/initializers/posthog.rb` -- PostHog Ruby client setup

---

## Checklist

- [ ] Redirect-based events use `track_event_on_redirect`, not inline JS
- [ ] Turbo Stream events use `turbo_stream_action_tag(:analytics_track)`
- [ ] Purchase and conversion events include `dedupe_key`
- [ ] `render_pending_analytics` called at end of `<body>`, not in `<head>`
- [ ] Critical events (account creation, purchase) tracked server-side via `track_server_event`
- [ ] Webhook tracking passes UTM attribution explicitly
- [ ] Client-side events do not manually include UTM params
