---
name: system-docs
description: >-
  Load relevant application system docs before working on a subsystem. Finds
  docs that match the current task, reads them for context, and reminds you to
  update them when behavior changes.
argument-hint: "[subsystem or task description]"
---

# System Docs

Load application-level system documentation from `docs/` before working on a subsystem.

## When To Use This Skill

- before modifying a subsystem such as auth, payments, AI, jobs, or broadcasting
- when `cb-plan` or `cb-work` need application context beyond conventions
- when writing code that touches documented behavior

## Step 1: Identify Relevant Docs

<task_context> #$ARGUMENTS </task_context>

If the task context above is empty, infer it from the current conversation.

Search `docs/` directly using file names, headings, and frontmatter. Load only the docs that are clearly relevant to the task.

Common examples:

- `docs/auth/overview.md`
- `docs/auth/accounts.md`
- `docs/auth/consent.md`
- `docs/ai/overview.md`
- `docs/ai/prompt_engine.md`
- `docs/frontend/stimulus_controllers.md`
- `docs/frontend/asset_pipeline.md`
- `docs/jobs.md`
- `docs/background_broadcasting.md`
- `docs/email.md`
- `docs/payments/overview.md`
- `docs/analytics.md`
- `docs/plans.md`
- `docs/app_generator.md`

## Step 2: Read And Absorb

Read only the docs that are clearly relevant to the current task.

Output confirmation:

```text
System docs loaded:
  - docs/example.md — [1-line summary]
```

If nothing matches:

```text
System docs: no matching docs for this task.
```

## Step 3: Keep Docs Current

When you change behavior that a system doc describes:

1. tell the user which doc is affected
2. recommend updating it
3. if the task includes docs work, update it in the same change
