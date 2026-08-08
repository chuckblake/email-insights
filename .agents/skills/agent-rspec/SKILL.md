---
name: agent-rspec
description: Manages the RSpec testing workflow for AI agents — handles when to run baselines, development specs, post-work validation, failure categorization, and test-fix plan creation. Use this skill whenever running tests, checking the test suite, debugging test failures, or completing implementation work that needs test validation. Triggers on "run tests", "test suite", "rspec", "run specs", "check tests", "baseline tests", "post tests", "test diff", "categorize failures", "verify tests pass", or after completing any plan/implementation work.
---

# Agent RSpec Workflow

Structured testing workflow that eliminates false positives, categorizes failures, and creates plans for pre-existing issues. All rspec execution goes through `bin/agent-rspec` — never construct rspec commands manually.

## Before Writing Any Test Code

Read testing conventions first:
- `docs/conventions/testing/rspec/overview.md` — Non-negotiable rules
- Then the relevant spec type doc from `docs/conventions/testing/rspec/`

Key rules from conventions:
- Fixtures only, never factories
- Fixture FK ordering: `:accounts` before `:users` before `:startups`
- `expect().to` syntax, never `should`
- Never `destroy_all` or `delete_all` in tests
- Never assert exact record counts

## The Three Modes

### 1. Development Mode (during active coding)

For fast feedback while writing code and specs:

```bash
bin/agent-rspec run spec/models/foo_spec.rb spec/jobs/bar_job_spec.rb
```

This runs `--fail-fast` against specific files. Use it after writing each spec file or implementation unit. Fix failures immediately before moving on.

### 2. Baseline Mode (before starting work on a plan)

Capture the test suite state before touching any code:

```bash
bin/agent-rspec baseline <work-name>
```

This runs `db:test:prepare` then the full suite, saving JSON results to `tmp/rspec/YYYY-MM-DD-<work-name>-baseline.json`. The work-name should match the plan name or feature being implemented (e.g., `top-match-candidate-set`).

**When to run baseline:** At the start of a work session, before implementing a plan. Not needed for every small change — just when starting a significant piece of work.

### 3. Post Mode (after completing a plan)

Capture the test suite state after implementation:

```bash
bin/agent-rspec post <work-name>
```

Same as baseline but saves to `-post.json`. Then immediately run the diff:

```bash
bin/agent-rspec diff <work-name>
```

## Reading Diff Output

The diff command categorizes every failure into one of three buckets:

| Category | Meaning | Action |
|----------|---------|--------|
| `OUR_SPEC` | Failure in a spec file we created or modified | Fix immediately |
| `OUR_CODE` | Failure caused by code we changed (spec file untouched) | Fix immediately |
| `UNRELATED` | Failure in code we didn't touch | Investigate briefly, then document |

It also reports:
- **Fixed tests** — were failing in baseline, now passing (good!)
- **Pre-existing failures** — failed in both baseline and post (not our problem)
- **New failures** — failed in post but not baseline (investigate)

The diff also saves a JSON summary to `tmp/rspec/YYYY-MM-DD-<work-name>-diff.json` for programmatic consumption.

## The Full Workflow

### When implementing a plan:

1. **Baseline** (once, at the start):
   ```bash
   bin/agent-rspec baseline <plan-name>
   ```

2. **Develop** (iteratively, per implementation unit):
   ```bash
   bin/agent-rspec run spec/models/new_model_spec.rb
   ```
   Fix failures before proceeding to the next unit.

3. **Validate** (once, after all units complete):
   ```bash
   bin/agent-rspec post <plan-name>
   bin/agent-rspec diff <plan-name>
   ```

4. **Triage** the diff:
   - `OUR_SPEC` / `OUR_CODE` failures: fix them now
   - `UNRELATED` new failures: investigate — if truly unrelated, document in a test-fix plan
   - Pre-existing failures: document in a test-fix plan

5. **Create test-fix plan** if needed (see below)

### Quick suite check (no baseline needed):

```bash
bin/agent-rspec suite
```

Runs `db:test:prepare` + full suite with progress output. Use for a quick sanity check when you don't need the baseline/post comparison.

## Creating Test-Fix Plans

When the diff reveals pre-existing or unrelated failures, create a plan so they can be addressed in a separate branch:

**Path:** `plans/test-fixes/YYYY-MM-DD-<work-name>.md`

**Template:**

```markdown
---
title: "Test Fixes from <Work Name>"
status: planned
priority: p3
created: YYYY-MM-DD
created_by: <git user>
tags: [test-fixes]
---

# Test Fixes from <Work Name>

## Context

- **Branch:** <current branch>
- **Commit:** <most recent commit hash>
- **Plan:** <plan we were working on>
- **Baseline:** `tmp/rspec/YYYY-MM-DD-<work-name>-baseline.json`
- **Post:** `tmp/rspec/YYYY-MM-DD-<work-name>-post.json`
- **Diff:** `tmp/rspec/YYYY-MM-DD-<work-name>-diff.json`

## Pre-Existing Failures

<List each failure with file path, description, and suggested fix>

## Unrelated Regressions

<List any new failures in files we didn't touch, with investigation notes>
```

Create the `plans/test-fixes/` directory if it doesn't exist. These plans are picked up in a new branch — don't fix pre-existing failures in the current feature branch.

## Common Issues

### Fixture FK violations
The most common "all tests fail" scenario. Caused by stale test DB data, not by code changes. `bin/agent-rspec baseline` and `bin/agent-rspec post` both run `db:test:prepare` first, which fixes this. If you hit FK violations during development mode, run:
```bash
bin/rails db:test:prepare
```

### Tests pass individually but fail in suite
Usually fixture ordering. Ensure fixture declarations list `:accounts` before `:users` before `:startups`.

### Flaky tests
If a test passes sometimes and fails others, note it in the test-fix plan with the `flaky` tag rather than spending time debugging during feature work.
