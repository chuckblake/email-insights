---
title: "Git Worktrees"
description: "Git worktree conventions for isolated feature development with Rails credential symlinking"
category: workflow
applies_to: [git, worktree, feature-development]
last_updated: 2026-08-01
---

# Git Worktrees

Use git worktrees for isolated feature development. Worktrees let you work on multiple branches simultaneously without stashing or switching. In generated PostgreSQL apps, each linked worktree also gets its own port, cloned development database, and fresh test database automatically. See [Worktree Development Isolation](../development/worktrees.md) for the operational contract.

## Always Use the Skill

**Always use `/cb:worktree` to create worktrees.** Never run `git worktree add` manually. The skill handles Rails credential symlinking automatically, which is easy to forget and painful to debug when missing.

```
/cb:worktree add stripe webhooks
```

## Sibling Directory Pattern

Worktrees are created in a sibling directory, not inside the project:

```
parent/
  my-app/                          # main repo (your working copy)
  my-app-worktrees/                # worktree container (auto-created)
    26-04-01-stripe-webhooks/      # individual worktree
    26-04-01-fix-auth-timeout/     # another worktree
```

The container is `../<project-name>-worktrees/` relative to the project root.

**Why sibling directories (not nested)?**
- Avoids `.gitignore` issues -- nested worktrees would need gitignore entries
- Cleaner paths -- no risk of accidentally committing worktree contents
- IDE-friendly -- each worktree is a separate project root you can open independently
- No interference with the main repo's file watchers or build tools

## Branch Naming

Format: `YY-MM-DD-feature-description`

Use the current date and a short kebab-case description:

| Branch | Description |
|--------|-------------|
| `26-04-01-add-password-reset` | New feature |
| `26-04-01-fix-api-timeout` | Bug fix |
| `26-04-01-refactor-auth-module` | Refactoring |

The date prefix keeps branches sorted chronologically and makes it easy to identify stale ones.

## Rails Credential Symlinking

The `/cb:worktree` skill automatically symlinks credential keys from the main repo into the worktree:

- `config/master.key`
- `config/credentials/development.key` (if present)
- `config/credentials/test.key` (if present)

This is necessary because Rails credential keys are gitignored -- they exist in your main working copy but won't be in a fresh worktree checkout. Without these symlinks, `rails credentials:edit`, `bin/dev`, and the test suite will all fail.

The skill uses absolute paths for symlinks so they work regardless of your current directory.

## Managing Worktrees

**List all worktrees:**
```bash
git worktree list
```

**Remove a worktree:**
```bash
git worktree remove ../my-app-worktrees/26-04-01-feature-name
```

**Prune stale entries** (worktrees whose directories were deleted):
```bash
git worktree prune
```

**Delete the branch** after removing the worktree (if merged or no longer needed):
```bash
git branch -d 26-04-01-feature-name
```

## Cleanup Checklist

When done with a worktree:

1. Commit and push any remaining changes
2. Merge or PR the branch as needed
3. Remove the worktree: `git worktree remove ../my-app-worktrees/<branch>`
4. Delete the branch if merged: `git branch -d <branch>`
5. Prune stale entries: `git worktree prune`

## Setup in New Worktree

After `/cb:worktree` creates a worktree and links its credentials, start the app normally:

```bash
bin/dev
```

In a PostgreSQL app, `bin/dev` automatically runs `bin/worktree-env`. On first allocation it chooses a free port, records unique development and test database names in `.worktree-env`, and clones the primary development database into the worktree database. The clone is already migrated, so do not run `bin/rails db:migrate` merely to initialize a new worktree.

You may still need dependency installation when the branch changes dependencies:

- `bundle install` -- if the Gemfile differs from main
- `yarn install` or equivalent -- if JS dependencies changed

Run migrations only when the feature branch introduces migrations not already present in the cloned source. To replace this worktree's development database with current primary development data, stop processes holding database connections and run `bin/worktree-env --refresh-db`.

Apps generated with `--sqlite` do not ship the PostgreSQL-only harness. The `/cb:worktree` skill handles credential symlinking in either case, but dependency installation depends on what changed between branches.
