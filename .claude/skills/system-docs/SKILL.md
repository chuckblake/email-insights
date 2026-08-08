---
name: system-docs
description: >-
  Load relevant application system docs before working on a subsystem. Scans
  docs/*.md frontmatter to find docs that match the current task, reads them for
  context, and reminds you to update them when behavior changes. Also guides
  writing new system docs. Invoke when working on any application subsystem —
  auth, payments, AI, jobs, broadcasting, analytics, accounts, email, consent,
  prompts, or any feature area that may have a system doc.
  Triggers on: system doc, architecture, subsystem, "how does X work",
  or when cb:plan / cb:work need application context beyond conventions.
argument-hint: "[subsystem or task description]"
allowed-tools: ["Read", "Grep", "Glob", "Bash"]
---

# System Docs

Load application-level system documentation from `docs/` before working on a subsystem. These docs describe **how the application works** — architecture, configuration, data flow, and subsystem-specific patterns. They complement `docs/conventions/` (which covers generic coding patterns).

## When to Use This Skill

- Before modifying a subsystem (auth, payments, AI, jobs, etc.)
- When `cb:plan` or `cb:work` need application context beyond conventions
- When you need to understand how a feature area is architected
- When writing code that touches a documented subsystem

## Step 1: Identify Relevant Docs

<task_context> #$ARGUMENTS </task_context>

**If the task context above is empty**, infer it from the current conversation.

Scan `docs/*.md` (excluding `docs/conventions/` and `docs/plans/`) to find docs relevant to your task. Use Glob and Read to inspect frontmatter fields — especially `applies_to` and `description` — to match.

**Find all system docs:**

Use `Glob` with pattern `docs/*.md` to list available docs, then use `Read` on each file (reading just the first 8 lines) to check frontmatter for relevance.

**Match docs to your task using these signals:**

| Signal | How to Match |
|--------|-------------|
| `applies_to` tags | Direct keyword match against your task |
| `description` field | Semantic match — does the description relate to what you're doing? |
| `title` field | Obvious match by subsystem name |

**Common mappings** (non-exhaustive — always scan frontmatter for the authoritative list):

| Working On | Likely Docs |
|-----------|-------------|
| User auth, sessions, login | `docs/auth/overview.md` |
| Account model, tenancy, onboarding | `docs/auth/accounts.md` |
| Cookie consent, GDPR | `docs/auth/consent.md` |
[//]: # AI_SYSTEM_SYSDOCS
| AI features, LLM, prompts | `docs/ai/overview.md`, `docs/ai/prompt_engine.md` |
[//]: # /AI_SYSTEM_SYSDOCS
| Stimulus controllers | `docs/frontend/stimulus_controllers.md` |
| Asset pipeline, CSS, JS | `docs/frontend/asset_pipeline.md` |
| Background jobs | `docs/jobs.md` |
| Real-time updates, Action Cable | `docs/background_broadcasting.md` |
| Email, mailers | `docs/email.md` |
| Payments, Stripe, coupons | `docs/payments/overview.md`, `docs/payments/coupons.md` |
| Schema changes | `docs/workflow/schema_change_checklist.md` |
| File uploads, ActiveStorage | `docs/frontend/active_storage_uploads.md` |
| Deployment, Kamal | `docs/operations/kamal_patterns.md` |
| Docker, containers | `docs/environments/docker.md` |
| Environments | `docs/environments.md` |
| Tracking, PostHog, GTM | `docs/analytics.md` |
| Plans, workflow | `docs/plans.md` |
| Generator, template | `docs/app_generator.md` |

**Load only docs relevant to your task** — not all of them.

## Step 2: Read and Absorb

Read matched docs with the Read tool. Absorb the context — architecture, configuration, key patterns, file locations, and constraints.

**Output confirmation:**

```
System docs loaded:
  - docs/auth/overview.md — [1-line summary of what's relevant to your task]
  - docs/auth/accounts.md — [1-line summary]
```

If no system docs match your task, say so and move on:

```
System docs: no matching docs for this task.
```

## Step 3: Keep Docs Current

**When you change behavior that a system doc describes, you MUST:**

1. Tell the user: "This change affects behavior documented in `docs/X.md` — it should be updated."
2. If the user agrees, update the doc to reflect the new behavior.
3. Update the `last_updated` field in the frontmatter.

**Do NOT silently modify documented systems without flagging the doc.**

## Writing New System Docs

When building a new subsystem that doesn't have a doc yet, create one in `docs/`. Follow this structure:

### Frontmatter

```yaml
---
title: "Subsystem Name"
description: "One-line description of what this doc covers"
category: application
applies_to: [keyword1, keyword2, keyword3]
last_updated: YYYY-MM-DD
---
```

- `title` — Human-readable subsystem name
- `description` — Concise description used for matching (be specific)
- `category` — Usually `application` or `architecture`
- `applies_to` — Array of keywords that help match this doc to tasks. Include the subsystem name, related gems, and key concepts.
- `last_updated` — Date of last meaningful update

### Body Structure

```markdown
# Subsystem Name

## Overview
One paragraph: what this subsystem does and why it exists.

## Architecture
How it's structured — key classes, services, concerns, and their relationships.

## Configuration
Environment variables, initializers, credentials, and external service setup.

## Key Patterns
The important patterns specific to this subsystem — how to do things the right way.

## Files
Key files and directories, with brief descriptions.

## Troubleshooting
Common issues and how to resolve them.
```

Adapt the structure to what the subsystem needs. Small subsystems may skip sections. The goal is: a developer (or AI agent) reading this doc should understand the subsystem well enough to work on it confidently.

### Naming

Use lowercase, snake_case: `docs/subsystem_name.md`

## What This Skill Does NOT Do

- **Does NOT load conventions** — use `conventions` or domain skills for that
- **Does NOT replace reading code** — docs provide context, not implementation details
- **Does NOT load all docs** — only the ones relevant to your task
