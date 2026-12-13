@AGENTS.md

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

email_insights is a Rails 8 application built with Hotwire, Stimulus, Tailwind CSS, PostgreSQL, and SolidQueue for background processing.

Email Insights publishes a reviewed customer journey every week. Members sign in for the timeline, findings and private screenshots. Public sign-up is closed during the beta; the homepage collects early-access emails (`BetaSignup`) instead. See [publication](docs/email-insights/publication.md) and [Render setup](docs/email-insights/render.md). The Monday Experiment workflow remains available to staff.

## Engineering Principles

Four behavioral rules that frame every change in this repo. When in doubt, reach for these before tooling.

1. **Think Before Coding** — State your understanding of the task and the tradeoffs you see before editing. If the task is non-trivial or ambiguous, sketch it with `/cb:plan` first. Shipping the wrong change fast is worse than shipping the right change slow.
2. **Simplicity First** — Reach for the smallest change that solves the problem. No premature abstractions, no speculative flexibility, no scaffolding for hypothetical future work. Three similar lines is better than a bad abstraction.
3. **Surgical Changes** — Touch only the code the task requires. Unrelated cleanup, drive-by refactors, and "while I'm here" edits belong in separate commits or separate PRs. If you see something worth fixing, note it and move on.
4. **Goal-Driven Execution** — Define the success criteria before you start — usually a failing RSpec example or a specific user-visible behavior. You're done when that criterion passes and the baseline test suite still does, not when the code compiles.

## Critical Rules

1. **MANDATORY: Run `/conventions` before writing ANY code** — this loads project coding patterns from `docs/conventions/`. You MUST output a "Conventions loaded:" confirmation block listing which docs you read. If you skip this, you WILL produce code that violates project patterns. No exceptions.
2. **MANDATORY: Read the relevant `docs/` file before working on ANY feature** — if a subsystem has a doc in `docs/`, read it first. The docs tell you how the system actually works.
3. **MANDATORY: ALWAYS use `/cb:plan` to plan work** — it loads conventions automatically and writes plans to `plans/`. Never use `/ce:plan`, superpowers planning skills, or any other planning skill directly.
4. **MANDATORY: ALWAYS use `/cb:work` to begin work** — it loads conventions, executes via ce:work, and writes tests. Never use `/ce:work` or any other work skill directly.
5. **MANDATORY: Never edit files while on `main`** — the `cb-branch-guard` hook blocks it. Start feature work with `/cb:start` (creates the worktree and launches planning) or `/cb:worktree` for an ad-hoc worktree. Never use unrelated worktree skills or manual `git worktree` flows.
6. **MANDATORY: Run `/compound-engineering:ce-compound` after non-trivial work** — bug fixes with a surprising root cause, design decisions that survived review, integration gotchas, performance wins. Writes a file to `docs/solutions/` so the planner surfaces this knowledge next time instead of repeating the mistake. Skip for routine feature work with a clear path. See `docs/solutions/README.md` for what counts.
7. **MANDATORY: Update `app/views/support/` whenever you ship a user-facing change** — the Support page at `/support` is the canonical in-app manual for operators and agents. Any change to UI, routes, workflow steps, API endpoints, or settings must update the matching section partial in the same PR. If you skip this, the docs rot silently and the Support page starts lying.
8. **MANDATORY: When you ship a feature that is part of a new account's core setup flow, add a step to `Onboarding::Checklist::STEPS`** — `app/services/onboarding/checklist.rb` is the single source of truth for the `/getting_started` guide. Each step's completion is computed from real account data (never faked), and points at a route + a `/support` anchor. The onboarding integrity spec (`spec/services/onboarding/checklist_spec.rb`) fails if a step's route or support anchor stops resolving, so keep them honest.

## Documentation Structure

This project maintains living documentation in `docs/`. Six tiers:

- **`docs/` (root)** — Application architecture docs. These describe how specific systems in the application work: analytics, broadcasting, AI, deployment, staging, Docker, etc. Each doc covers a complete subsystem with its architecture, configuration, patterns, and troubleshooting.
- **`docs/conventions/`** — General programming conventions. These are coding patterns, style rules, and best practices that apply across the entire codebase: Ruby/Rails patterns, RSpec testing, admin UI, Turbo Streams, schema changes, etc.
- **`docs/patterns/`** — The pattern library: executable-quality recipes for features the app might add (CSV import, entitlements, hierarchy, etc.), classified KERNEL / PATTERN / GENERATOR / SKIP. See `docs/patterns/README.md`.
- **`docs/decisions/`** — Architecture Decision Records: numbered stack decisions, `accepted` or `open`. See `docs/decisions/README.md`.
- **`docs/solutions/`** — Institutional learnings. One file per non-trivial problem we've solved, in category subdirectories with linted frontmatter (`bin/lint-solutions` in CI). Read by planners before starting new work (via `compound-engineering:research:learnings-researcher`), written by `/compound-engineering:ce-compound` after work completes. Retired docs move to `docs/solutions-archive/`. See `docs/solutions/README.md`.
- **`docs/learnings/`** — Synthesized architecture patterns ("how does this subsystem work, and how do I extend it correctly?"). Built by `/cb:learn-build` from docs, archived plans, and feature commits; read via `/cb:learn`. See `docs/learnings/README.md`.

Two root files accrete alongside the docs: **`CONCEPTS.md`** (domain vocabulary — one term, one definition) and **`DECISIONS.md`** (decision log — question, decision, alternatives table).

### Patterns & Decisions

`docs/patterns/` holds recipes for features not yet built (need X? read the pattern, then scaffold); `docs/decisions/` holds the ADRs behind the stack. The `/patterns` skill loads the right docs. Guardrails:

- **ALWAYS read the matching pattern doc AND `docs/patterns/bonding_rules.md` before scaffolding a new feature or model** — and update (or create) the pattern doc in the same PR as the feature. The bonding rules are the contract: tenancy, job idiom, schema rules, UI slots, minimum tests.
- **ALWAYS check `docs/decisions/` before proposing a stack change** — accepted ADRs are settled (supersede, don't diverge); open ADRs state an invariant every PR must preserve.
- **One pattern per PR.** Don't scaffold two pattern-sized features in one branch.

### Documentation Rules

**ALWAYS run `/conventions` before writing code.** This is rule #1 for a reason. The conventions skill loads the right convention docs for whatever you're about to write. No shortcuts, no exceptions.

**ALWAYS read the relevant `docs/` file before working on a feature.** These docs describe how each subsystem actually works. Don't guess — read first.

**ALWAYS tell the user when you change behavior that a `docs/` file describes.** Say which doc may need updating. Don't silently modify documented systems.

**ALWAYS create a new doc when building a new subsystem.** Follow the existing format: architecture overview, configuration, patterns, files, troubleshooting.

### Available Skills

| Skill | Purpose |
|-------|---------|
| `/conventions` | Load coding conventions (routes to domain skills) |
| `/conventions:{domain}` | Load specific domain conventions (architecture, data-layer, domain, frontend, hotwire, integrations, operations, testing) |
| `/conventions-review` | Review completed work against conventions |
| `/conventions-update` | Create or update convention docs |
| `/conventions-index` | Sync convention skill index |
| `/patterns` | Load the pattern library + bonding rules before building a feature |
| `/cb:start` | Spin up a worktree for a backlog issue and launch planning inside it |
| `/cb:plan` | Plan work with convention context |
| `/cb:work` | Execute work with conventions + tests |
| `/cb:done` | End-of-feature ceremony: ce-compound → gates → commit → push → open PR |
| `/cb:cleanup` | Post-merge teardown: issue → done, delete branch + worktree |
| `/cb:fix-gh` | Fix whatever blocks a PR from merging (red CI, conflicts) |
| `/cb:add-item` | Shape an idea into a backlog issue |
| `/system-docs` | Load architecture docs from `docs/` |
| `/plans-sweep` | Verify plan status, archive completed plans |
| `/agent-rspec` | RSpec testing workflow — baselines, diffs, failure categorization |
| `/impeccable teach` | One-time: gather design context → `PRODUCT.md` + `DESIGN.md` (run before `bin/setup_brand apply`) |
| `/impeccable critique` | UX design review against the context in `PRODUCT.md` |
| `/impeccable audit` | Technical quality checks (a11y, performance, responsive) |
| `/impeccable polish` | Final pass before shipping UI work |
| `/compound-engineering:ce-brainstorm` | Explore a problem before committing to a solution |
| `/compound-engineering:ce-review` | Multi-persona code review of a branch or diff |
| `/compound-engineering:ce-compound` | Document a solved problem → `docs/solutions/` (mandatory after non-trivial work) |

## Commands

```bash
bin/dev                           # Start Rails server + Tailwind watch + SolidQueue worker
bin/rails db:migrate              # Run migrations
bin/rails db:seed                 # Load seed data
bin/agent-rspec run spec/path     # Run specs with --fail-fast (development)
bin/agent-rspec baseline <name>   # Full suite baseline before work
bin/agent-rspec post <name>       # Full suite after work
bin/agent-rspec diff <name>       # Compare baseline vs post, categorize failures
bin/agent-rspec suite             # Full suite with db:test:prepare
bin/rubocop                       # Run Ruby style checks
bin/brakeman                      # Run security scan
bin/jobs                          # Start SolidQueue worker process
bin/setup_db                      # Bootstrap database from dump
bin/worktree-env --refresh-db     # Re-clone this linked worktree's dev DB (PostgreSQL only)
bin/setup_domain                  # Update domain references
bin/setup_brand                   # Review/apply brand config (config/brand.yml + DESIGN.md)
bin/ci                            # Run CI pipeline locally
bin/lint-solutions                # Validate docs/solutions frontmatter (CI gate)
bin/index-solutions               # Regenerate docs/solutions/INDEX.md (--check in CI)
bin/detect-recurrence             # Report recurring bug classes (promotion candidates)
```

**IMPORTANT:** Never run `bundle exec rspec` or `rspec` directly. Always use `bin/agent-rspec` — it handles `db:test:prepare` and structured output. See `/agent-rspec` for the full workflow.

`bin/dev` loads `bin/worktree-env` automatically in linked PostgreSQL worktrees, allocating an isolated port and cloning the primary development database on first use. Do not run a manual migration merely to initialize a fresh worktree; see `docs/development/worktrees.md` for refresh behavior, tunables, and test-database isolation.

## Architecture

- **Accounts & Multi-tenancy**: Account → User model, subscriptions, access control — see `docs/auth/accounts.md`
- **Admin**: Namespaced under `admin/` with `AdminConstraint` route guard — see `docs/conventions/frontend/admin_ui_patterns.md`
- **API & agent discovery**: `api/v1` namespace with bearer-token auth (`ApiAuthentication`), uniform `{ok:, result:}` envelope, and a single `Api::EndpointCatalog` allow-list driving `GET /api/v1` discovery, `/.well-known/agent.json`, OpenAPI 3.1, and `/llms.txt` — kept honest by `spec/requests/api/discovery_drift_spec.rb`
- **Onboarding & Support**: `Onboarding::Checklist::STEPS` drives `/getting_started` (completion computed from real account data); `/support` renders anchored section partials from `app/views/support/` — both guarded by integrity specs (Critical Rules #7–8)
- **Registration gates**: `config/initializers/registrations.rb` — `registrations_open` master switch, shipped `false` for the beta (coming-soon page, POSTs bounce to sign-in, closed OAuth signup; saved users still sign in) and `registrations_invite_only` (single-use codes, admin CRUD at `/admin/invite_codes`) — see `docs/auth/invite_codes.md`
- **AI/LLM**: ruby_llm + anthropic gems, Ai::Client service layer, pgvector via neighbor — see `docs/ai/overview.md`
- **Auth**: Custom bcrypt passwords, database sessions, magic links, OAuth, impersonation — see `docs/auth/overview.md`
- **Background jobs**: SolidQueue queues, thread pools, prioritization — see `docs/jobs.md`
- **Broadcasting**: Turbo Streams over Action Cable with Solid Cable — see `docs/background_broadcasting.md`
- **Brand & Design**: `config/brand.yml` (Rails wiring) + `DESIGN.md` (design tokens, owned by Impeccable) + `PRODUCT.md` (brand context). Bridged by `bin/setup_brand`. See `docs/conventions/frontend/brand.md`.
- **CSS**: Two Tailwind entrypoints — `application.css` (front-end) and `admin.css` (admin panel with BEM)
- **Email**: Mailers with letter_opener + premailer-rails inline CSS — see `docs/email.md`
- **JS**: Importmap + Stimulus controllers (no bundler) — see `docs/frontend/stimulus_controllers.md`
- **Monitoring**: Sentry, PostHog analytics, GTM — see `docs/analytics.md`
- **Payments**: Stripe Checkout + webhooks (commented out in routes by default) — see `docs/payments/overview.md`
- **PromptEngine**: Prompt rendering and execution for AI features — see `docs/ai/prompt_engine.md`
- **Storage**: Active Storage with Cloudflare R2 (S3-compatible)

Convention docs (`docs/conventions/`): loaded automatically by `/conventions`.

## Plans

Plans live in `plans/` with YAML frontmatter. See `docs/plans.md` for conventions.

- ALWAYS use `/cb:plan` to plan work. Never use `/ce:plan`, superpowers planning skills, or any other planning skill directly. ALWAYS use `/cb:work` to begin work. Never use `/ce:work` or any other work skill directly. Follow `docs/plans.md` always when planning.
- Naming: `{type}-{description}.md`
- Completed plans archived to `.plans-archive/`

## Testing

- Conventions in `docs/conventions/testing/rspec/` (run `/conventions:testing` to load)
- System specs use Cuprite (headless Chrome)
- VCR cassettes for external API mocking
- Essential coverage only — no performance or edge case tests unless asked
- Never write helper specs or view specs

## Git Workflow

Ship via pull request: `/cb:done` pushes the feature branch and opens a PR (`.cb/config.yml` → `ship.mode: pr`). NEVER merge a feature branch into `main` locally, and never `git push` directly to `main` (the `guard-bash` hook blocks it). The full loop:

```
/cb:add-item → /cb:start (worktree + plan) → /cb:work → /cb:done (push + PR) → merge on GitHub → /cb:cleanup
```

The `cb:*` skills are global (installed at `~/.claude/skills` from the cb-workflow repo); this repo carries the config (`.cb/config.yml`), hooks, and repo-local skills (`/conventions`, `/system-docs`, `/plans-sweep`, `/agent-rspec`).
