# Claude Code Skills

This app includes local [Claude Code skills](https://docs.anthropic.com/en/docs/claude-code/skills) in `.claude/skills/`.

## Skill Inventory

This template contains:

- **18 repo-local skills that ship by default**
- **+3 Innovent-only skills** in the Innovent profile
- **21 total skills** in the full template catalog

Workflow orchestration (`/cb:plan`, `/cb:work`, `/cb:done`, `/cb:start`, `/cb:cleanup`, …) is
NOT shipped in this repo — the `cb:*` skills are global, installed at `~/.claude/skills` from
the cb-workflow repo. This repo carries their per-repo config (`.claude/cb.yml`) and hooks.

Innovent-only skills:

- `/asana-sync`
- `/write-user-docs`
- `/admin-docs-generator`

## Core Skills (Always Shipped)

### Conventions

- `/conventions`
- `/conventions:architecture`
- `/conventions:data-layer`
- `/conventions:domain`
- `/conventions:frontend`
- `/conventions:hotwire`
- `/conventions:integrations`
- `/conventions:operations`
- `/conventions:testing`
- `/conventions-index`
- `/conventions-review`
- `/conventions-update`

### Docs, Testing, Utilities

- `/system-docs`
- `/agent-rspec`
- `/plans-sweep`
- `/rails-worktree`
- `/rails-view-variations`
- `/browser-test`

## Workflow Skills (global, not in this repo)

The day-to-day loop is driven by the global `cb:*` skills (`~/.claude/skills`, maintained in
the cb-workflow repo):

| Skill | Purpose | Requires Plugin |
|-------|---------|-----------------|
| `/cb:start` | Worktree + planning kickoff for a backlog issue | — |
| `/cb:plan` | Planning (loads repo conventions automatically) | `compound-engineering` (`ce-plan`) |
| `/cb:work` | Implementation + tests | `compound-engineering` (`ce-work`) |
| `/cb:done` | Learnings → gates → push → PR | `compound-engineering` (`ce-compound`) |
| `/cb:cleanup` | Post-merge teardown | — |

All repo-local skills above run without plugins.

## Recommended Plugins

Install via `bin/setup_claude`.

### Core

- [superpowers](https://github.com/anthropics/claude-plugins-official)
- [compound-engineering](https://github.com/EveryInc/compound-engineering-claude-code)

### Workflow

- [git-workflows](https://github.com/aviflombaum/git-workflows-claude-code)
- [plan-interview](https://github.com/aviflombaum/plan-interview-claude-code)

### Search

- [qmd](https://github.com/aviflombaum/qmd)

### Specialized

- [feature-dev](https://github.com/anthropics/claude-plugins-official)
- [skill-creator](https://github.com/anthropics/claude-plugins-official)
- [frontend-design](https://github.com/anthropics/claude-plugins-official)

## Configuration

- `.claude/settings.json` — permission rules, conflict guards, and hooks (guard-bash,
  cb-branch-guard, cb-worklog-check, session-start conventions reminder)
- `.claude/cb.yml` — per-repo cb workflow config (project key, backlog backend, worktree
  tool, ship mode)
