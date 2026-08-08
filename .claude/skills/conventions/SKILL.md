---
name: conventions
description: >-
  Load project coding conventions before writing code or using compound-engineering:ce-work. Invoke this skill whenever
  writing or modifying Ruby, Rails controllers, models, concerns, service objects,
  RSpec tests, fixtures, Stimulus controllers, Turbo Streams, Action Cable channels,
  admin views, background jobs (SolidQueue), analytics tracking, routes, database
  migrations, schema changes, JSONB accessors, mailers, or PromptEngine prompts.
  Also invoke when asked to follow conventions, check patterns, review code against
  standards, or when unsure about project patterns. Trigger keywords: convention,
  pattern, best practice, how do we, what's the pattern, coding standard, style guide,
  rspec, testing, turbo stream, broadcast, admin, job, queue, migration, schema,
  fixture, flash, notification, analytics, tracking, route, prompt engine.
  If you're writing any application code in this project, check conventions first.
---

# Project Conventions

<EXTREMELY_IMPORTANT>
**ALWAYS re-read convention docs with the Read tool before writing code, even if you read them earlier in this session.** Context compression means earlier reads may no longer be in your working memory. "I already loaded conventions" is NEVER an acceptable reason to skip reading them again. If you cannot point to the Read tool output in your recent context, you must re-read.

**ALWAYS output this confirmation before writing any code:**

```
Conventions loaded:
  - docs/conventions/architecture/coding_patterns.md
  - docs/conventions/testing/rspec/model_specs.md
```

If you skip this, conventions were not loaded. Stop and load them.
</EXTREMELY_IMPORTANT>

Convention docs live in `docs/conventions/` organized by domain. **Domain-specific skills exist** — if you know the domain, invoke the specific skill for targeted guidance:

## Quick Dispatch — Domain Skills

| Domain | Skill | When to Use |
|--------|-------|-------------|
| Architecture & Ruby | `conventions:architecture` | Service objects, concerns, error handling, refactoring |
| Data Layer | `conventions:data-layer` | Models, migrations, schema, queries, caching, JSONB |
| Domain | `conventions:domain` | Auth, multi-tenancy, routes |
| Frontend | `conventions:frontend` | Views, CSS, admin UI, forms, tables, Tailwind |
| Hotwire | `conventions:hotwire` | Turbo Streams/Frames, Stimulus, broadcasting |
| Integrations | `conventions:integrations` | APIs, SolidQueue, email, payments, analytics, AI |
| Operations | `conventions:operations` | Bin scripts, rake tasks, initializers, debugging |
| Testing | `conventions:testing` | Any RSpec spec, fixtures, test doubles |

**If you know the domain, invoke the domain skill directly.** If multiple domains apply, invoke each relevant one. Use this skill (`conventions`) when you need the full index or when work spans multiple domains.

---

## Full Convention Index

Use this index when you need to find specific docs across domains, or when domain skills aren't specific enough. Read the relevant docs using `Read` before writing code.

### Architecture & Ruby Patterns
Use when writing any Ruby class, method, concern, or service object.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/architecture/architecture.md` | Application architecture, layering, dependency direction |
| `docs/conventions/architecture/coding_patterns.md` | Service objects, concerns, method naming, YAGNI decisions |
| `docs/conventions/architecture/concerns.md` | Writing and organizing ActiveSupport::Concern modules |
| `docs/conventions/architecture/refactoring.md` | When and how to refactor, extraction patterns |
| `docs/conventions/architecture/rescue_and_logging.md` | Error handling, logging, rescue blocks |

### Data Layer
Use when working with models, database, caching, or data access patterns.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/data_layer/activerecord_patterns.md` | ActiveRecord idioms, query patterns, associations |
| `docs/conventions/data_layer/caching.md` | Caching strategies, cache keys, invalidation |
| `docs/conventions/data_layer/jsonb_data_accessors.md` | JSONB columns, data accessors, store_accessor |
| `docs/conventions/data_layer/searching.md` | Searchable concern, fuzzy text search, ILIKE patterns, association column search |
| `docs/conventions/data_layer/filtering.md` | Filterable concern, filter types (enum/boolean/date_range/scope), FilterHelper |
| `docs/conventions/data_layer/schema_conventions.md` | Schema design, column naming, index conventions |
| `docs/conventions/data_layer/state_records.md` | State machine patterns, status columns, transitions |

### Domain
Use when working with authentication, multi-tenancy, or routing.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/domain/authentication.md` | Auth patterns, session management, password handling |
| `docs/conventions/domain/multi_tenancy.md` | Account scoping, tenant isolation, current account |
| `docs/conventions/domain/authorization_patterns.md` | Authorization checks, admin constraints, role-based access |
| `docs/conventions/domain/route_naming.md` | Resource naming, namespace vs scope, nested routes |

### Frontend (Views, CSS, UI)
Use when working with views, CSS, admin UI, or frontend patterns.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/frontend/admin_context_menu.md` | Admin context menus, right-click patterns, dropdown actions |
| `docs/conventions/frontend/admin_ui_patterns.md` | Admin page structure, BEM component classes, CSS architecture |
| `docs/conventions/frontend/css_architecture.md` | Tailwind setup, custom CSS, design tokens |
| `docs/conventions/frontend/flash_messages.md` | Flash messages, toast notifications, notification patterns |
| `docs/conventions/frontend/forms.md` | Form patterns, validations, error display |
| `docs/conventions/frontend/interactive_overlays.md` | Modals, dialogs, slide-overs, dropdowns |
| `docs/conventions/frontend/layouts_and_views.md` | Layout structure, partials, content_for |
| `docs/conventions/frontend/micro_interactions.md` | Animations, transitions, loading states |
| `docs/conventions/frontend/icons.md` | Icon dispatcher, SVG vs Tabler themes, adding new icons |
| `docs/conventions/frontend/page_titles.md` | Setting page titles, content_for(:title), browser tab titles |
| `docs/conventions/frontend/pagination.md` | Kaminari pagination, themes, page_entries_info, Turbo Frame integration |
| `docs/conventions/frontend/selection_and_navigation.md` | Navigation patterns, active states, breadcrumbs |
| `docs/conventions/frontend/tables.md` | Data tables — sorting, pagination, bulk selection |
| `docs/conventions/frontend/tailwind.md` | Tailwind conventions, utility classes, component extraction |

### Hotwire (Turbo & Stimulus)
Use when working with Turbo Streams, Turbo Frames, Stimulus, or real-time updates.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/hotwire/background_broadcast_updates.md` | Broadcasting from background jobs |
| `docs/conventions/hotwire/hotwire_media.md` | Media handling with Hotwire, file uploads |
| `docs/conventions/hotwire/hotwire_performance.md` | Hotwire performance patterns, lazy loading |
| `docs/conventions/hotwire/optimistic_ui.md` | Optimistic updates, instant feedback patterns |
| `docs/conventions/hotwire/stimulus_communication.md` | Stimulus controller communication, outlets, events |
| `docs/conventions/hotwire/stimulus_patterns.md` | Stimulus controller patterns, lifecycle, targets |
| `docs/conventions/hotwire/stimulus_turbo_integration.md` | Combining Stimulus with Turbo, event handling |
| `docs/conventions/hotwire/turbo_drive.md` | Turbo Drive configuration, navigation, caching |
| `docs/conventions/hotwire/turbo_frames.md` | Turbo Frames, lazy loading, frame navigation |
| `docs/conventions/hotwire/turbo_streams.md` | Turbo Stream responses, replace vs update, DOM IDs |
| `docs/background_broadcasting.md` | System architecture — Action Cable setup, stream naming, full broadcast flow |

### Integrations
Use when working with external services, APIs, or third-party integrations.

| Doc | When to Read |
|-----|-------------|
[//]: # AI_SYSTEM_CONVENTIONS
| `docs/conventions/integrations/ai.md` | AI integration patterns, LLM client usage, prompt conventions |
[//]: # /AI_SYSTEM_CONVENTIONS
| `docs/conventions/integrations/analytics_tracking.md` | PostHog events, GTM, client-side tracking |
| `docs/conventions/integrations/email.md` | Mailers, email templates, delivery configuration |
| `docs/conventions/integrations/external_apis.md` | External API clients, error handling, retries |
| `docs/conventions/integrations/solid_queue_patterns.md` | Error handling, concurrency controls, recurring jobs, queue isolation |
| `docs/conventions/integrations/payments.md` | Stripe checkout, payment flow, webhooks |
| `docs/conventions/integrations/webhooks.md` | Webhook handling, verification, idempotency |

### Operations & Debugging
Use when debugging, writing scripts, or configuring the app.

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/operations/bin_scripts_and_tasks.md` | Bin scripts, rake tasks, automation |
| `docs/conventions/operations/debugging_and_prod_scripts.md` | Production console, debugging tools |
| `docs/conventions/operations/initializers_and_config.md` | Initializer patterns, configuration management |

### Testing (RSpec)
Use when writing or modifying any spec file.

Read the overview first, then the specific spec type:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/testing/rspec/overview.md` | Starting any testing work — critical rules, decision framework, anti-patterns |
| `docs/conventions/testing/rspec/fixtures.md` | Creating or modifying fixtures, setting up test data |
| `docs/conventions/testing/rspec/model_specs.md` | Testing validations, scopes, methods, callbacks |
| `docs/conventions/testing/rspec/request_specs.md` | Testing controllers, HTTP endpoints, authorization |
| `docs/conventions/testing/rspec/system_specs.md` | Writing end-to-end browser tests with Cuprite |
| `docs/conventions/testing/rspec/job_specs.md` | Testing background jobs, job chains, error handling |
| `docs/conventions/testing/rspec/channel_specs.md` | Testing Action Cable channels, subscriptions, broadcasts |
| `docs/conventions/testing/rspec/mailer_specs.md` | Testing email delivery, content, attachments |
| `docs/conventions/testing/rspec/isolation.md` | Stubbing, mocking, VCR, WebMock, test doubles |
| `docs/conventions/testing/rspec/dry_patterns.md` | Shared examples, custom matchers, DRY test patterns |
[//]: # AI_SYSTEM_TESTING
| `docs/conventions/testing/rspec/ai_integration_testing.md` | Testing AI/LLM integrations, VCR cassettes for API calls |
[//]: # /AI_SYSTEM_TESTING
| `docs/conventions/testing/rspec/data_format_migrations.md` | Testing data format migrations, schema change specs |

### Plans & Workflow
Use when creating implementation plans or structuring work.

| Doc | When to Read |
|-----|-------------|
| `docs/plans.md` | Plan conventions — frontmatter schema, directory structure, workflow |
