---
name: write-user-docs
description: Innovent-only orchestration skill for generating user-facing docs from manifest-driven workflows.
argument-hint: "[admin|users]"
---

# Write User Docs (Innovent-Only)

Generate or refresh user-facing docs from manifests.

## Innovent-Only

This workflow depends on docs + tasks that are not guaranteed in all generated apps.

## Preflight

Verify the playbook exists:

- `docs/user_docs/generate_admin_docs.md`

If missing:
- stop
- report missing dependency
- do not fabricate the workflow

## Mode

- `admin` (default)
- `users`

## Execution Rule

Keep this skill thin:
- read the canonical playbook
- execute the documented steps
- update docs + manifest bookkeeping
