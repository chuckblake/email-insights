---
title: "System Docs Overview"
description: "Master index of all system documentation with links organized by area"
category: reference
applies_to: [docs, index, documentation, overview, navigation]
last_updated: 2026-07-19
---

# System Docs Overview

Master index of all system documentation. Overview docs live at `docs/` top level for easy discovery; related docs are grouped in subdirectories.

## Core System Overviews

| Doc | Description |
|-----|-------------|
[//]: # AI_SYSTEM_DOCS
| [ai/overview.md](ai/overview.md) | AI service layer — `Ai::Client`, `Ai::Promptable`, provider abstraction, prompt caching |
[//]: # /AI_SYSTEM_DOCS
| [auth/overview.md](auth/overview.md) | Authentication — `has_secure_password`, sessions, magic links, OmniAuth, impersonation |
| [auth/accounts.md](auth/accounts.md) | Multi-tenancy — Account → User hierarchy, roles, subscription tracking |
| [jobs.md](jobs.md) | Background jobs — SolidQueue queue config, job inventory, error handling |
| [payments/overview.md](payments/overview.md) | Payments — Stripe Checkout, webhooks, Payment model |
| [email.md](email.md) | Email — mailers, letter_opener, premailer-rails inline CSS |
| [background_broadcasting.md](background_broadcasting.md) | Broadcasting — Turbo Streams over Action Cable, BackgroundBroadcastable |
| [analytics.md](analytics.md) | Analytics — PostHog, GTM, Sentry monitoring |
| [environments.md](environments.md) | Environments — development, preview, staging, production, credentials |
| [plans.md](plans.md) | Plan workflow — YAML frontmatter, lifecycle, conventions |
| [app_generator.md](app_generator.md) | Generated app overview — feature summary, setup, architecture |

## By Area

[//]: # AI_SYSTEM_DOCS
### AI & Prompting
- [ai/overview.md](ai/overview.md) — `Ai::Client` factory, `Ai::Promptable` DSL, providers, error hierarchy
- [ai/prompt_engine.md](ai/prompt_engine.md) — PromptEngine YAML format, `render()` and `execute()`, Promptable integration
[//]: # /AI_SYSTEM_DOCS

### Authentication & Accounts
- [auth/overview.md](auth/overview.md) — Session-based auth, magic links, OmniAuth, impersonation
- [auth/accounts.md](auth/accounts.md) — Account → User model, multi-tenancy, roles
- [auth/consent.md](auth/consent.md) — User consent tracking, terms of use, audit trail

### Frontend
- [frontend/asset_pipeline.md](frontend/asset_pipeline.md) — Propshaft, Tailwind dual entrypoint, importmap
- [frontend/stimulus_controllers.md](frontend/stimulus_controllers.md) — All 21 Stimulus controllers cataloged by category
- [frontend/active_storage_uploads.md](frontend/active_storage_uploads.md) — ActiveStorage direct uploads to S3/R2, progress tracking, CORS

### Background Processing
- [jobs.md](jobs.md) — SolidQueue queues, cron, job inventory
- [background_broadcasting.md](background_broadcasting.md) — Action Cable, stream naming, BackgroundBroadcastable

### Payments & Email
- [payments/overview.md](payments/overview.md) — Stripe Checkout flow, webhooks, Payment model
- [payments/coupons.md](payments/coupons.md) — Stripe coupons, promotion codes, admin UI, checkout integration
- [email.md](email.md) — Mailer stack, letter_opener, premailer-rails

### Monitoring
- [analytics.md](analytics.md) — PostHog events, GTM, Sentry error tracking

### Workflow
- [workflow/schema_change_checklist.md](workflow/schema_change_checklist.md) — Step-by-step checklist for database schema changes
- [workflow/code_cleanup.md](workflow/code_cleanup.md) — Systematic dead code detection and safe removal

### Operations
- [operations/kamal_patterns.md](operations/kamal_patterns.md) — Kamal aliases, safe command execution, avoiding duplicate writes
- [environments.md](environments.md) — Environment overview: development, preview, staging, production
- [environments/docker.md](environments/docker.md) — Docker Compose development setup

### Developer Workflow
- [plans.md](plans.md) — Plan system, frontmatter, lifecycle
- [app_generator.md](app_generator.md) — What the generator produces

### Conventions
- [conventions/](conventions/) — Code patterns and implementation guidelines (organized by domain)

### Patterns & Decisions
- [patterns/](patterns/README.md) — Pattern library: executable recipes for features the app might add, with the KERNEL/PATTERN/GENERATOR/SKIP taxonomy and [bonding rules](patterns/bonding_rules.md)
- [decisions/](decisions/README.md) — Architecture Decision Records (accepted + open) — check before proposing stack changes
