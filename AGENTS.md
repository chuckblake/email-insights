# AGENTS.md

This file provides guidance to Codex and other `AGENTS.md`-aware coding agents when working in this repository.

## Project Overview

email_insights is a Rails 8 application built with Hotwire, Stimulus, Tailwind CSS, PostgreSQL, and SolidQueue for background processing.

Email Insights publishes a reviewed customer journey every week. Members sign in for the timeline, findings and private screenshots. Public sign-up is closed during the beta; the homepage collects early-access emails (`BetaSignup`) instead. See [publication](docs/email-insights/publication.md) and [Render setup](docs/email-insights/render.md). The Monday Experiment workflow remains available to staff.

## Conventions & Skills

Check `docs/` and `.agents/skills/` before implementing. Key locations:

- `docs/conventions/` - cross-cutting coding conventions
- `docs/` - subsystem and architecture docs
- `.agents/skills/` - Codex-native repo skills
- `.claude/skills/` - preserved Claude repo skills
- `docs/CODEX_SKILLS.md` - how the Codex layer is structured and maintained

Use the Codex repo skills when they fit the task, especially:

- `conventions` and `conventions-*` before writing code
- `system-docs` before changing a documented subsystem
- `agent-rspec` for repo-standard test execution and validation

For planning and execution, follow `docs/plans.md` directly: write the plan into `plans/`
with YAML frontmatter before implementing. (The Claude Code layer drives this with the
global `cb:*` workflow skills; Codex follows the same plan conventions manually.)

The Claude layer remains in `.claude/`. The Codex layer lives in `.agents/skills/` so Codex behavior can evolve without changing Claude behavior.

## Commands

```bash
bin/dev                           # Start Rails server + Tailwind watch + SolidQueue worker
bin/rails db:migrate              # Run migrations
bin/rails db:seed                 # Load seed data
bin/agent-rspec run spec/path     # Run specs with --fail-fast
bin/agent-rspec baseline <name>   # Full suite baseline before work
bin/agent-rspec post <name>       # Full suite after work
bin/agent-rspec diff <name>       # Compare baseline vs post, categorize failures
bin/agent-rspec suite             # Full suite with db:test:prepare
bin/rubocop                       # Run Ruby style checks
bin/brakeman                      # Run security scan
bin/ci                            # Run CI pipeline locally
```

## Working Rules

- Load the relevant convention docs before writing code
- Read the matching `docs/*.md` subsystem doc before changing documented behavior
- Tell the user when a code change makes a system doc stale
- Keep plans in `plans/` and follow `docs/plans.md`
- Prefer additive Codex changes in `.agents/skills/` over editing `.claude/skills/`

## Architecture Map

- Authentication and sessions - `docs/auth/overview.md`
- Accounts and multi-tenancy - `docs/auth/accounts.md`
- Consent tracking - `docs/auth/consent.md`
- AI and prompt architecture - `docs/ai/overview.md`, `docs/ai/prompt_engine.md`
- Asset pipeline and Stimulus - `docs/frontend/asset_pipeline.md`, `docs/frontend/stimulus_controllers.md`
- Background jobs - `docs/jobs.md`
- Broadcasting - `docs/background_broadcasting.md`
- Email - `docs/email.md`
- Payments - `docs/payments/overview.md`
- Analytics - `docs/analytics.md`
- Generator provenance - `docs/app_generator.md`

## Plans

Plans live in `plans/` and follow `docs/plans.md`.

- Naming is normally `{type}-{description}.md`
- Status should move through `planned`, `in-progress`, `partial`, and `implemented`
- Completed plans move to `.plans-archive/`
- Deferred plans move to `.plans-icebox/`
