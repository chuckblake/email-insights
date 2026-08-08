# Solutions — Institutional Learnings

This directory is the team's **compound memory**. Each file documents one solved problem so the next person (or agent) doesn't have to rediscover it.

<!-- BEGIN solutions-count -->
**0 solutions across 0 categories.** See [INDEX.md](INDEX.md) for the grouped listing.
<!-- END solutions-count -->

This corpus holds **per-problem solutions** — one file per solved bug or decision. For synthesized, load-bearing architecture **patterns**, see [`docs/learnings/`](../learnings/) and its [`INDEX.md`](../learnings/INDEX.md).

## How it works

**Write side** — after solving a non-trivial bug, making a non-obvious design decision, or finishing a feature where the approach wasn't obvious:

```
/compound-engineering:ce-compound
```

The skill interviews you briefly about what was tricky, what you tried, what worked, and writes a markdown file here with structured frontmatter.

**Read side** — `/cb:plan` (which wraps `compound-engineering:ce-plan`) automatically searches this directory before planning new work. Matching prior solutions are surfaced so the plan can build on them instead of repeating mistakes.

The `compound-engineering:research:learnings-researcher` agent also searches here on demand.

## What belongs here

- **Bugs whose root cause was non-obvious** — the stack trace pointed one way, the fix was elsewhere. Future-you will thank past-you.
- **Design decisions that survived review** — why we picked A over B, and what trade-offs we accepted. Especially when the answer wasn't obvious from the code alone.
- **Integration gotchas** — third-party APIs that behave unexpectedly, framework quirks, environmental assumptions that bit us.
- **Performance wins** — the query we rewrote, the index we added, the N+1 we missed; include before/after numbers.
- **Migration patterns** — data migrations that worked at scale, backfill approaches, rollback strategies we validated.

## What does NOT belong here

- Routine feature work with a clear path. (That's just code — commit message is enough.)
- Style or formatting decisions. (Those live in `docs/conventions/`.)
- System architecture overviews. (Those live in `docs/*.md`, e.g. `docs/ai/overview.md`.)
- Running to-dos or in-flight plans. (Those live in `plans/`.)

A good rule: if someone 6 months from now would have to re-debug or re-decide this from scratch, write it here.

## Layout and file format

Solutions live in **category subdirectories** — one per problem class:

```
docs/solutions/
  architecture-patterns/  best-practices/      build-errors/
  conventions/            database-issues/     design-patterns/
  developer-experience/   integration-issues/  logic-errors/
  runtime-errors/         security-issues/     test-failures/
  tooling-decisions/      ui-bugs/             workflow-issues/
```

Each solution is one markdown file named `short-slug-YYYY-MM-DD.md`, with YAML frontmatter validated by `bin/lint-solutions` (runs in CI):

- **Required on every doc:** `title`, `module`, `date` (YYYY-MM-DD), `problem_type`, `component`, `severity` (critical/high/medium/low)
- **Required on bug-track docs** (problem_type is a bug class like `runtime_error`, `logic_error`, `test_failure`): `symptoms`, `root_cause`, `resolution_type`
- **`category`** (optional) must equal the parent directory name when present
- `problem_type` routes the directory: bug classes (`build_error`, `test_failure`, `runtime_error`, `performance_issue`, `database_issue`, `security_issue`, `ui_bug`, `integration_issue`, `logic_error`) vs knowledge classes (`best_practice`, `documentation_gap`, `workflow_issue`, `developer_experience`, `architecture_pattern`, `design_pattern`, `tooling_decision`, `convention`)

Example frontmatter (produced by `ce-compound`):

```yaml
---
title: "Webhook retries double-charged accounts under concurrent delivery"
module: payments
date: 2026-01-15
problem_type: integration_issue
component: service_object
severity: high
symptoms: ["duplicate Payment rows", "Stripe dashboard shows one charge"]
root_cause: wrong_api
resolution_type: code_fix
tags: [stripe, webhooks, idempotency]
---
```

## Tooling

| Command | Purpose |
|---------|---------|
| `bin/lint-solutions` | Validate every solution's frontmatter contract (CI gate) |
| `bin/index-solutions` | Regenerate [INDEX.md](INDEX.md) + the count above (`--check` in CI verifies it's current) |
| `bin/detect-recurrence` | Report-only: flags problem classes that keep recurring — candidates for promotion into a `docs/conventions/` rule |

## Maintenance

- **Recurring problems get promoted.** When `bin/detect-recurrence` shows the same cluster three times, the fix belongs in `docs/conventions/` (a rule) or the code (a guard), not a fourth solution doc.
- **Stale docs get retired, not deleted.** When a solution no longer matches the codebase (the API changed, the class was renamed), either update it in place or move it to [`docs/solutions-archive/`](../solutions-archive/) so search stops surfacing it as current.
- **Periodic refresh.** Every month or two, run `/compound-engineering:ce-compound-refresh` (or skim INDEX.md) to catch citation drift — renamed classes, moved files, changed APIs quietly invalidate old docs.
