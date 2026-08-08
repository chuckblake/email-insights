---
name: rails-worktree
description: Manage Git worktrees with local boot files for Rails apps. Creates worktrees under .worktrees/, syncs .env* files, and links credential keys when present.
argument-hint: "[create|list|switch|sync-local|cleanup] [name] [from-branch]"
---

# Rails Worktree

Use this skill when working in parallel branches for a Rails repo.

## Preflight

Before running commands, verify this repo has `bin/rails-worktree`.

If missing:
- stop
- tell the user this repo does not include the helper script
- offer fallback `git worktree` commands

## Command

```bash
bin/rails-worktree <command> [args...]
```

## Commands

- `create <name> [from-branch]`
- `list` / `ls`
- `switch <name>` / `go <name>`
- `sync-local <name>` / `sync <name>`
- `cleanup` / `clean`

## Naming Rule

Use flat names (no `/`) to avoid nested directories under `.worktrees/`.
