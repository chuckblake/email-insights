---
name: conventions-review
description: >-
  Review completed work against project conventions. Run this after implementing
  a feature, fixing a bug, or completing any code change to verify conventions
  were followed. Accepts flexible scope: a file path, git commit/ref, branch diff,
  or abstract description like "admin section" or "the mailer I just wrote".
  Triggers on: "review conventions", "check conventions", "did I follow conventions",
  "conventions review", "review against patterns", "check my code against standards",
  or after completing implementation work. Use this proactively after finishing
  any significant code change — don't wait to be asked.
---

# Conventions Review

Post-implementation review that audits code changes against project convention docs.

## Why This Exists

The `/conventions` skill loads conventions *before* writing code. This skill checks *after* code is written to catch violations that slipped through — especially useful when conventions were skipped, when multiple files interact in ways that cross convention boundaries, or when reviewing someone else's work.

## Step 1: Determine Scope

The user provides scope in one of these forms. Figure out which one they mean:

| Input | How to resolve |
|-------|---------------|
| **File path(s)** — `app/models/user.rb` | Read those files directly |
| **Git ref** — `HEAD`, `abc123`, `main..feature` | Run `git diff <ref>` or `git show <ref>` to get changed files and diffs |
| **Branch diff** — (no explicit ref) | Run `git diff HEAD` for unstaged, or `git diff --cached` for staged |
| **Abstract scope** — "admin section", "the job I just wrote", "mailer changes" | Search the codebase to identify relevant files. If ambiguous, ask the user to clarify before proceeding |

If no scope is provided, default to `git diff HEAD` (all uncommitted changes). If that's empty, try `git diff HEAD~1` (last commit).

**Always confirm the scope with the user before proceeding:**
> "I'll review these files against conventions: [list]. Look right?"

## Step 2: Identify Relevant Conventions

Based on the files in scope, determine which convention docs apply. Use this mapping:

| File pattern | Convention docs to load |
|---|---|
| `app/models/**`, `app/concerns/**` | `architecture/coding_patterns.md`, `data_layer/activerecord_patterns.md`, `data_layer/jsonb_data_accessors.md` (if JSONB) |
| `app/controllers/**` | `architecture/coding_patterns.md`, `domain/route_naming.md` |
| `app/controllers/admin/**`, `app/views/admin/**` | `frontend/admin_ui_patterns.md`, `frontend/tables.md` |
| `app/views/**` | `frontend/page_titles.md`, `frontend/flash_messages.md`, `hotwire/turbo_streams.md` |
| `app/jobs/**` | `integrations/solid_queue_patterns.md` |
| `app/mailers/**` | `integrations/email.md` |
| `spec/**` | `testing/rspec/overview.md` + specific type (`model_specs.md`, `request_specs.md`, etc.) |
| `config/routes.rb` | `domain/route_naming.md` |
| `db/migrate/**` | `data_layer/schema_conventions.md` |
| `app/javascript/**` | `hotwire/stimulus_patterns.md`, `integrations/analytics_tracking.md` |
| Any `rescue`/`begin` block | `architecture/rescue_and_logging.md` |
| Any `broadcast`/`turbo_stream` | `hotwire/turbo_streams.md`, `hotwire/background_broadcast_updates.md` |
| Stripe/payment related | `integrations/payments.md` |
[//]: # AI_SYSTEM_REVIEW
| AI/LLM related | `integrations/ai.md` |
[//]: # /AI_SYSTEM_REVIEW
| Analytics/tracking related | `integrations/analytics_tracking.md` |
| Webhooks related | `integrations/webhooks.md` |

Read each relevant convention doc in full. Don't skim — the details matter for catching violations.

## Step 3: Print Conventions Being Checked

Before starting the review, explicitly list what you're checking:

```
Conventions Review
==================
Scope: [description of what's being reviewed]
Files: [list of files]

Checking against these conventions:
  1. docs/conventions/architecture/coding_patterns.md — Service objects, concerns, method naming
  2. docs/conventions/architecture/architecture.md — Ruby idioms, Rails conventions
  3. docs/conventions/testing/rspec/model_specs.md — Model spec patterns
  ...
```

This confirmation serves two purposes: it shows the user the skill is actually working, and it lets them catch if a relevant convention was missed.

## Step 4: Audit

For each convention doc, review the code in scope and check for violations. Be specific — reference line numbers and quote the convention rule being violated.

**For each violation found, report:**
- The file and line number
- The convention rule being violated (quote it)
- What the code does instead
- A concrete fix

**For each convention that passes, report:**
- A one-line confirmation (e.g., "coding_patterns.md — All service objects follow single-responsibility pattern")

## Step 5: Summary

```
Results
=======
Passed: 4/6 conventions
Violations: 2

1. [VIOLATION] rescue_and_logging.md
   app/services/sync_service.rb:42 — Bare `rescue => e` without logging.
   Convention: "Always log rescued exceptions with context"
   Fix: Add `Rails.logger.error("SyncService failed: #{e.message}", error: e)`

2. [VIOLATION] rspec/model_specs.md
   spec/models/user_spec.rb:15 — Using `create` where `build` would suffice.
   Convention: "Prefer build over create unless persistence is needed"
   Fix: Change `create(:user)` to `build(:user)`

3. [PASS] coding_patterns.md — Service object structure follows conventions
4. [PASS] ruby_rails_patterns.md — Naming and idioms consistent
5. [PASS] route_naming.md — RESTful resource naming correct
6. [PASS] solid_queue_patterns.md — Job error handling follows patterns
```

## Important

- Read the actual convention docs every time — don't rely on memory of what they say. Convention docs get updated.
- Be strict but fair — only flag genuine violations, not style preferences that aren't covered by the docs.
- If a convention doc is ambiguous about whether something is a violation, note it as a **suggestion** rather than a violation.
- Don't flag things the convention docs don't cover. This isn't a general code review — it's specifically about project conventions.
