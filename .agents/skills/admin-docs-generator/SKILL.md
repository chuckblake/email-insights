---
name: admin-docs-generator
description: Innovent-only workflow to generate support-facing admin docs from a route-backed manifest.
argument-hint: "[generate admin docs / regenerate admin docs / refresh admin manifest]"
---

# Admin Docs Generator (Innovent-Only)

Create and maintain support-facing admin docs.

## Innovent-Only

This skill assumes admin user-doc tooling exists in the repo.

## Preflight

Verify required paths:

- `docs/user_docs/generate_admin_docs.md`
- `docs/user_docs/admin/`

If missing:
- stop
- report missing dependencies
- do not generate speculative structure

## Modes

- Manifest refresh only
- Full generate/regenerate

## Execution

Use repo tasks/playbook as source of truth and keep route coverage/status tracking in the manifest.
