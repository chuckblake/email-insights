---
title: "Analytics & Monitoring"
description: "PostHog product analytics, Google Tag Manager, and Sentry error tracking architecture"
category: application
applies_to: [analytics, posthog, gtm, sentry, monitoring]
last_updated: 2026-03-13
---

# Analytics & Monitoring

This app uses three services for analytics and error tracking: **PostHog** (product analytics), **Google Tag Manager** (marketing pixel orchestration), and **Sentry** (error tracking and performance monitoring).

For tracking conventions and how to instrument events in code, see `docs/conventions/integrations/analytics_tracking.md`.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  Client (Browser)                                               │
│  ┌──────────────┐  ┌──────────────┐  ┌────────────────────────┐│
│  │ PostHog JS   │  │ GTM          │  │ Turbo Stream Actions   ││
│  │ (auto-track) │  │ (GA4, etc.)  │  │ analytics_track/       ││
│  │              │  │              │  │ analytics_identify/    ││
│  │              │  │              │  │ analytics_reset        ││
│  └──────┬───────┘  └──────┬───────┘  └───────────┬────────────┘│
└─────────┼─────────────────┼───────────────────────┼─────────────┘
          │                 │                       │
          ▼                 ▼                       │
   PostHog Cloud     Google Analytics         (triggers PostHog JS)
                     LinkedIn Ads
                     etc.

┌─────────────────────────────────────────────────────────────────┐
│  Server (Rails)                                                 │
│  ┌──────────────────┐  ┌──────────────┐  ┌────────────────────┐│
│  │ PosthogTracking  │  │ UtmTracking  │  │ Sentry             ││
│  │ (server events)  │  │ (attribution)│  │ (errors + perf)    ││
│  └──────┬───────────┘  └──────────────┘  └──────┬─────────────┘│
└─────────┼────────────────────────────────────────┼──────────────┘
          ▼                                        ▼
   PostHog Cloud                            Sentry Cloud
```

**Dual-tracking strategy:** Critical business events (account creation, purchases) are tracked server-side via PostHog Ruby client so they cannot be blocked by ad blockers. UI events (button clicks, page views) are tracked client-side via PostHog JS.

## Services

### PostHog (Product Analytics)

PostHog handles all product analytics -- event tracking, user identification, feature flags, and session replay.

**Server-side:** The `posthog-ruby` gem initializes a global `POSTHOG_CLIENT` constant in `config/initializers/posthog.rb`. The `PosthogTracking` controller concern provides `track_server_event` for reliable server-side event capture.

**Client-side:** The PostHog JS SDK is loaded via `app/views/layouts/beacons/_posthog.html.erb`. It auto-tracks page views, auto-captures clicks, and provides the `posthog` global for custom event tracking. If a user is signed in, the partial calls `posthog.identify()` with their UUID, email, and name.

**Turbo Stream integration:** Three custom Turbo Stream actions (`analytics_track`, `analytics_identify`, `analytics_reset`) defined in `app/javascript/custom_turbo_stream_actions.js` allow server-side code to trigger client-side PostHog calls during Turbo Stream responses.

### Google Tag Manager (Marketing Pixels)

GTM acts as a container for third-party marketing scripts (Google Analytics 4, LinkedIn Insight Tag, Facebook Pixel, etc.). The GTM snippet is loaded via `app/views/layouts/beacons/_google_tag_manager.html.erb`.

GTM fires based on `dataLayer` events pushed by PostHog JS. This means you configure conversion events in PostHog, and GTM picks them up via the PostHog-GTM integration -- no additional client-side instrumentation needed.

### Sentry (Error Tracking & Performance)

Sentry captures unhandled exceptions and performance data. Configured in `config/initializers/sentry.rb`, it runs only in `production` and `staging` environments.

Configuration:
- Breadcrumbs from Active Support and HTTP loggers
- Traces sample rate at 10% (adjustable)
- Environment tag matches `Rails.env`

## Credentials

All analytics credentials are stored in Rails encrypted credentials, per environment:

```yaml
# credentials/production.yml.enc (and staging.yml.enc)
sentry:
  dsn: https://examplePublicKey@o0.ingest.sentry.io/0

posthog:
  api_key: phc_xxxxxxxxxxxxxxxxxxxxxxxxxxxx
  host: https://us.i.posthog.com        # optional, defaults to us.i.posthog.com

google_tag_manager:
  container_id: GTM-XXXXXXX
```

Each service degrades gracefully when credentials are missing:
- **PostHog:** `POSTHOG_CLIENT` is `nil`; `PosthogTracking#track_server_event` returns early; JS partial renders nothing
- **GTM:** Partial renders nothing
- **Sentry:** Initializer skips `Sentry.init`

This means development environments work without any analytics keys configured.

## UTM Attribution

The `UtmTracking` controller concern captures UTM parameters (`utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`) on any incoming request and stores them in a 30-day httponly cookie using last-touch attribution.

These UTM params can be included with server-side PostHog events to attribute conversions back to marketing campaigns. Client-side PostHog JS handles UTM capture automatically.

## Files

### Initializers
| File | Purpose |
|------|---------|
| `config/initializers/posthog.rb` | PostHog Ruby client (`POSTHOG_CLIENT` constant) |
| `config/initializers/sentry.rb` | Sentry error tracking and performance monitoring |

### Controller Concerns
| File | Purpose |
|------|---------|
| `app/controllers/concerns/posthog_tracking.rb` | `track_server_event` for server-side PostHog events |
| `app/controllers/concerns/utm_tracking.rb` | UTM parameter capture in 30-day cookie |

### Views
| File | Purpose |
|------|---------|
| `app/views/layouts/beacons/_posthog.html.erb` | PostHog JS SDK + user identification |
| `app/views/layouts/beacons/_google_tag_manager.html.erb` | GTM script + noscript iframe |

### JavaScript
| File | Purpose |
|------|---------|
| `app/javascript/custom_turbo_stream_actions.js` | Custom Turbo Stream actions for analytics |

## Gems

| Gem | Purpose |
|-----|---------|
| `posthog-ruby` | Server-side PostHog client |
| `sentry-ruby` | Sentry error tracking core |
| `sentry-rails` | Sentry Rails integration (automatic exception capture, breadcrumbs) |

## See Also

- `docs/conventions/integrations/analytics_tracking.md` — How to track events in controllers and views
