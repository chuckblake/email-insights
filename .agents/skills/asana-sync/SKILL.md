---
name: asana-sync
description: Innovent-only workflow for syncing Asana tasks with local plans/. Verifies local tooling first, then runs audit or sync tasks.
argument-hint: "[--audit]"
user-invocable: true
---

# Asana Sync (Innovent-Only)

Synchronize Asana tasks with local `plans/`.

## Innovent-Only

Use this only in repos that include Innovent Asana tooling and credentials.

## Preflight

Verify local tooling exists before any action:

- `lib/tools/asana/`
- `lib/tasks/asana.rake`

If missing:
- stop
- tell the user this repo does not yet include Asana sync tooling
- do not invent task IDs, field IDs, or project mappings

## Workflow

1. Inspect available rake tasks under `lib/tasks/asana.rake`.
2. Prefer audit/dry-run first.
3. Summarize exact command before mutating operations.
4. Execute only after user confirmation for write actions.
