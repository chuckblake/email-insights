# EmailInsights

Email Insights publishes one reviewed customer journey each week. Readers can preview issues; members sign in for the interactive inbox timeline, source-linked findings and email screenshots. Public sign-up is closed during the beta: the homepage collects early-access emails in `beta_signups` instead. The [publication guide](docs/email-insights/publication.md) covers Postmark, agent access, model configuration and scheduling. A fictional sample is available at `/reports/summit-supply`.

The separate **Monday Experiment** remains available to staff. In that workflow, staff turn permissioned competitor-email evidence into one qualified, customer-specific lifecycle experiment or an explicit quiet week. Start with the [product contract](docs/email-insights/product-contract.md) and use the [concierge operations runbook](docs/email-insights/operations.md) for onboarding, weekly delivery, decision capture, and pilot evaluation.

## Setup

On a new development machine with PostgreSQL, pgvector, Chromium, and mise, run `bin/setup-builder`. For a production deployment, follow the [Render guide](docs/email-insights/render.md).

```bash
mise install        # Install pinned Ruby + Node (or asdf install / rbenv install)
bundle install      # Install gems
bin/setup_db        # Bootstrap database
bin/setup_brand     # Review brand state (see "Brand & Design" below)
bin/validate_setup  # Verify configuration
bin/dev             # Start development server
```

### Language Versions

This app pins its Ruby and Node versions so your dev environment can't
silently drift when Homebrew upgrades something on your host.

- **`.ruby-version`** — read by mise, asdf, rbenv, chruby, RVM, and Bundler.
- **`.tool-versions`** — read by mise and asdf; also pins Node.

Recommended tooling: [mise](https://mise.jdx.dev) (one Rust binary,
multi-language, active development). `asdf` and `rbenv + fnm` also work.
Whichever you pick, running its `install` command in this directory will
install the exact versions the app expects.

### Brand & Design

This app ships Rails-side brand config split across two files:

- **`config/brand.yml`** — Rails wiring (app display name, logo path, favicon dir, mailer copy, `color_mapping`). Edit by hand.
- **`DESIGN.md`** — Design tokens (colors, typography). Owned by [Impeccable](https://impeccable.style) and created by `/impeccable teach` in Claude Code. Also writes `PRODUCT.md` (brand context for AI design review).

Impeccable is installed by default via `bin/setup_claude`, so `/impeccable teach`, `/impeccable critique`, `/impeccable audit`, and `/impeccable polish` (23 commands total) are available out of the box.

Workflow:

```bash
# 1. In a Claude Code session:
/impeccable teach          # Interactive — writes PRODUCT.md and DESIGN.md

# 2. In your editor:
#    Open config/brand.yml, fill in color_mapping to point Rails semantic slots
#    (primary, accent, foreground, etc.) at the DESIGN.md token names Impeccable chose.
#    Drop your logo in app/assets/images/ and favicon set in public/.

# 3. Propagate:
bin/setup_brand apply      # Regenerates theme.css, logo partial, mailer header,
                           # and favicon <link> tags from brand.yml + DESIGN.md
```

`bin/setup_brand` (no args) prints a review of current state. See [`docs/conventions/frontend/brand.md`](docs/conventions/frontend/brand.md) for the full convention.

### Learnings loop

This app uses [Compound Engineering](https://github.com/EveryInc/compound-engineering-plugin) (installed by default) to compound team knowledge over time.

- **After** solving a non-trivial bug or making a non-obvious design decision, run `/compound-engineering:ce-compound` in a Claude Code session. It interviews you and writes a markdown file to [`docs/solutions/`](docs/solutions/).
- **Before** planning new work, `/cb:plan` and `compound-engineering:ce-plan` search `docs/solutions/` for relevant prior solutions. Matching learnings are surfaced so the plan builds on them instead of rediscovering the same problems.

See [`docs/solutions/README.md`](docs/solutions/README.md) for what counts as a learning, what doesn't, and the file format.

## Development

| Command | Description |
|---------|-------------|
| `bin/dev` | Start Rails + Tailwind + SolidQueue worker via [Overmind](https://github.com/DarthSim/overmind) |
| `bin/worktree-env` | In linked PostgreSQL worktrees, allocate an isolated port and databases and clone development data on first use. Loaded automatically by `bin/dev`. |
| `bin/rubocop` | Run style checks |
| `bin/brakeman` | Run security scan |
| `bin/herb` | Run ERB linting |
| `bin/ci` | Run full CI locally (Brakeman + RuboCop + Herb + RSpec + importmap audit) |
| `rspec` | Run tests |

## Scripts

This app ships with scripts beyond the Rails defaults. Each lives in [`bin/`](bin/).

### Setup & Validation

| Script | Description |
|--------|-------------|
| [`bin/setup_db`](bin/setup_db) | Create databases, run migrations, and seed. Optionally pass a pg_dump path to restore from a backup. |
| [`bin/worktree-env`](bin/worktree-env) | PostgreSQL-only linked-worktree harness for isolated ports and databases. Use `--refresh-db` to replace this worktree's development database with a fresh clone. See [`docs/development/worktrees.md`](docs/development/worktrees.md). |
| [`bin/setup_credentials`](bin/setup_credentials) | Interactive walkthrough that opens the credentials editor for each environment with guidance on which keys to set. |
| [`bin/setup_claude`](bin/setup_claude) | Install Claude Code CLI and recommended plugins (superpowers, compound-engineering, git-workflows, etc.). Safe to re-run. |
| [`bin/setup_domain`](bin/setup_domain) | Replace the placeholder domain (`emailinsights.com`) in storage, deploy, and mailer configs. Usage: `bin/setup_domain example.com` |
| [`bin/setup_brand`](bin/setup_brand) | Review (default) or `apply` brand state. Reads `config/brand.yml` + `DESIGN.md` and regenerates `theme.css`, the logo partial, the mailer header, and favicon `<link>` tags. See [`docs/conventions/frontend/brand.md`](docs/conventions/frontend/brand.md). |
| [`bin/validate_setup`](bin/validate_setup) | Post-generation health check — verifies system deps, core files, credentials, brand state, database, engines, and runs the test suite. |

### CI & Quality

| Script | Description |
|--------|-------------|
| [`bin/ci`](bin/ci) | Runs the full CI pipeline locally: Brakeman, RuboCop, Herb (ERB lint), RSpec, and importmap audit. |
| [`bin/rubocop`](bin/rubocop) | RuboCop wrapper. |
| [`bin/brakeman`](bin/brakeman) | Brakeman security scanner wrapper. |
| [`bin/herb`](bin/herb) | ERB linter via `@herb-tools/linter`. |

### Operations & Deployment

| Script | Description |
|--------|-------------|
| [`bin/backup`](bin/backup) | Database backup to Cloudflare R2. Supports `--list` and `--cleanup` flags. |
| [`bin/sync-plans`](bin/sync-plans) | Sync `plans/` directory from `origin/main` without pulling other changes. |
| [`bin/development-db-dump`](bin/development-db-dump) | Dump the development database. |
| [`bin/development-db-sync`](bin/development-db-sync) | Sync development database from a remote source. |
| [`bin/staging-db-sync`](bin/staging-db-sync) | Sync staging database. |
| [`bin/staging-exec`](bin/staging-exec) | Run a command on the staging server. |
| [`bin/staging-runner`](bin/staging-runner) | Run a Rails runner command on staging. |
| [`bin/prod-exec`](bin/prod-exec) | Run a command on the production server. |
| [`bin/prod-runner`](bin/prod-runner) | Run a Rails runner command in production. |

## Credentials

This app uses [Rails encrypted credentials](https://guides.rubyonrails.org/security.html#environmental-security) with per-environment files. Run [`bin/setup_credentials`](bin/setup_credentials) for an interactive setup, or edit manually:

```bash
bin/rails credentials:edit -e development
bin/rails credentials:edit -e test
bin/rails credentials:edit -e production
```

### Required Credentials

| Group | Keys | Used By |
|-------|------|---------|
| **llm** | `openai`, `anthropic` | AI/LLM features via [RubyLLM](https://github.com/crmne/ruby_llm) — [`config/initializers/ruby_llm.rb`](config/initializers/ruby_llm.rb) |
| **stripe** | `secret_key`, `webhook_secret` | Payment processing — [`config/initializers/stripe.rb`](config/initializers/stripe.rb) |
| **cloudflare** | `r2_access_key_id`, `r2_secret_access_key`, `r2_endpoint` | File storage (S3-compatible) — [`config/storage.yml`](config/storage.yml) |
| **google** | `client_id`, `client_secret` | Google OAuth sign-in — [`config/initializers/omniauth.rb`](config/initializers/omniauth.rb) |
| **linkedin** | `client_id`, `client_secret` | LinkedIn OAuth sign-in — [`config/initializers/omniauth.rb`](config/initializers/omniauth.rb) |
| **sentry** | `dsn` | Error tracking (production/staging) — [`config/initializers/sentry.rb`](config/initializers/sentry.rb) |
| **posthog** | `api_key`, `host` | Product analytics — [`config/initializers/posthog.rb`](config/initializers/posthog.rb) |
| **google_tag_manager** | `container_id` | GTM tracking — rendered in layout beacons |

**Development** — use sandbox/test keys. Cloudflare is optional (falls back to local disk storage).

**Test** — typically mirrors development. Only LLM, Stripe, and OAuth keys are needed (for VCR cassette recording and integration tests). Storage, analytics, and error tracking use test stubs.

**Production** — all groups required with live values.

See [`SETUP_TODO.md`](SETUP_TODO.md) for remaining setup items.

## Claude Code Skills

This app ships with local [Claude Code skills](https://docs.anthropic.com/en/docs/claude-code/skills) in [`.claude/skills/`](.claude/skills/) that teach Claude your project's patterns.

Skill counts:

- 18 repo-local skills by default
- +3 Innovent-only skills in the Innovent profile
- 21 total in the full template catalog

| Skill | Description |
|-------|-------------|
| `/conventions` | Load project coding conventions before writing code. Dispatches to domain-specific sub-skills based on what you're working on. **Run this before writing any code.** |
| `/system-docs` | Load application system docs (auth, payments, AI, etc.) for architecture context. |
| `/conventions-review` | Post-implementation audit against conventions. Run after completing a feature or fix. |
| `/plans-sweep` | Housekeeping — verify plan status against code, archive completed plans. |
| `/agent-rspec` | RSpec workflow helper for baseline/post/diff and failure categorization. |
| `/rails-worktree` | Worktree workflow with Rails credential handling. |

Day-to-day workflow (plan → work → done → cleanup) is driven by the global `cb:*` skills
(installed at `~/.claude/skills` from the cb-workflow repo). This repo carries their
per-repo config in [`.cb/config.yml`](.cb/config.yml) plus the enforcement hooks.

`/conventions` also dispatches to 8 domain-specific sub-skills (architecture, data-layer, domain, frontend, hotwire, integrations, operations, testing) that you can invoke directly.

See [`CLAUDE_SKILLS.md`](CLAUDE_SKILLS.md) for the full reference, plugin dependencies, and recommended plugins.

Run [`bin/setup_claude`](bin/setup_claude) to install Claude Code and recommended plugins.

## Codex Skills

This app also ships with a Codex-facing agent layer:

- [`AGENTS.md`](AGENTS.md) — repo instructions for Codex and other `AGENTS.md`-aware agents
- [`.agents/skills/`](.agents/skills/) — Codex-native repo skills
- [`docs/CODEX_SKILLS.md`](docs/CODEX_SKILLS.md) — maintenance model and workflow guidance for the Codex layer

The Claude and Codex layers are intentionally separate. `.claude/` remains the Claude source of truth, while `.agents/skills/` is free to diverge where Codex needs different behavior.

## Documentation

The [`docs/`](docs/) directory contains system documentation and coding conventions.

### System Docs (`docs/*.md`)

High-level guides for each major subsystem. Each has YAML frontmatter describing its scope.

| Doc | Covers |
|-----|--------|
| [`system_docs_overview.md`](docs/system_docs_overview.md) | Master index of all system docs |
| [`auth/overview.md`](docs/auth/overview.md) | Authentication — `has_secure_password`, sessions, magic links, OmniAuth, impersonation |
| [`auth/accounts.md`](docs/auth/accounts.md) | Multi-tenancy — Account → User hierarchy, roles, subscription tracking |
| [`auth/consent.md`](docs/auth/consent.md) | User consent tracking — terms of use, privacy policy, audit trail |
| [`ai/overview.md`](docs/ai/overview.md) | AI/LLM architecture — `Ai::Client`, `Ai::Promptable`, provider abstraction |
| [`ai/prompt_engine.md`](docs/ai/prompt_engine.md) | PromptEngine — YAML prompts, `render()`, Promptable integration |
| [`frontend/stimulus_controllers.md`](docs/frontend/stimulus_controllers.md) | All 21 Stimulus controllers cataloged by category |
| [`frontend/asset_pipeline.md`](docs/frontend/asset_pipeline.md) | Propshaft, Tailwind dual entrypoint, importmap |
| [`payments/overview.md`](docs/payments/overview.md) | Stripe Checkout flow, webhook + fallback activation, Payment record lifecycle |
| [`jobs.md`](docs/jobs.md) | SolidQueue configuration — queue names, thread pools, concurrency control |
| [`email.md`](docs/email.md) | Mailer setup — letter_opener (dev), premailer-rails, layout and template patterns |
| [`analytics.md`](docs/analytics.md) | PostHog, Google Tag Manager, and Sentry integration |
| [`background_broadcasting.md`](docs/background_broadcasting.md) | Turbo Streams broadcasting from background jobs via Action Cable |
| [`plans.md`](docs/plans.md) | Plan file conventions — directory structure, YAML frontmatter, workflow |
| [`app_generator.md`](docs/app_generator.md) | Overview of the generator that built this app and what it ships |

### Convention Docs (`docs/conventions/`)

Coding patterns, style rules, and best practices organized by domain. These are loaded by the `/conventions` skill and audited via `/conventions-review`.

| Directory | Topics |
|-----------|--------|
| [`architecture/`](docs/conventions/architecture/) | Service objects, concerns, method design, error handling, refactoring |
| [`data_layer/`](docs/conventions/data_layer/) | ActiveRecord patterns, schema design, caching, JSONB, state machines |
| [`domain/`](docs/conventions/domain/) | Authentication, multi-tenancy, route naming |
| [`frontend/`](docs/conventions/frontend/) | Admin UI, CSS architecture, Tailwind, forms, tables, flash messages, icons, pagination |
| [`hotwire/`](docs/conventions/hotwire/) | Turbo Streams/Frames/Drive, Stimulus patterns, Action Cable broadcasting |
| [`integrations/`](docs/conventions/integrations/) | AI, analytics, email, external APIs, SolidQueue, payments, webhooks |
| [`operations/`](docs/conventions/operations/) | Bin scripts, initializers, debugging and production scripts |
| [`testing/rspec/`](docs/conventions/testing/rspec/) | Overview, model/request/system/job/channel/mailer specs, fixtures, DRY patterns |
