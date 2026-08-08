---
title: "Plans"
description: "Plan conventions, YAML frontmatter format, directory structure, and workflow"
category: application
applies_to: [plans, workflow, project-management]
last_updated: 2026-03-13
---

# Plans

Plans are lightweight design documents that live in `plans/` at the project root. They describe upcoming work -- features, refactors, bug fixes, or investigations -- before implementation begins.

## Purpose

Plans serve two audiences:

1. **Developers** -- break down complex work into phases, track what is done vs. remaining, and leave context for future sessions.
2. **AI agents** -- Claude Code reads plans to understand what you are building and why. Starting a coding session with "read the plan" gives the agent full context.

## Directory Structure

```
plans/                   # Active plans
.plans-archive/          # Completed or cancelled plans
.plans-icebox/           # Low-priority / deferred ideas
```

- **Active plans** live in `plans/`. These are things you intend to work on.
- **Completed plans** move to `.plans-archive/` once all work is done and merged.
- **Icebox plans** go to `.plans-icebox/` for ideas that are valid but not prioritized.

## File Naming

Plan files use the pattern `{type}-{description}.md`:

```
plans/
├── feature-user-invitations.md
├── fix-session-expiry-bug.md
├── refactor-billing-service.md
├── spike-vector-search-options.md
└── chore-upgrade-rails-8.md
```

Common type prefixes:
- `feature-` -- new functionality
- `fix-` -- bug fix
- `refactor-` -- restructuring without behavior change
- `spike-` -- investigation or proof of concept
- `chore-` -- maintenance, upgrades, cleanup

## YAML Frontmatter

Every plan starts with YAML frontmatter:

```yaml
---
title: User Invitation System
status: planned
priority: p2
created: 2026-03-15
effort: medium
tags: [auth, onboarding]
---
```

### Fields

| Field | Required | Description |
|-------|----------|-------------|
| `title` | Yes | Human-readable name for the plan |
| `status` | Yes | Current state (see values below) |
| `priority` | Yes | Urgency level |
| `created` | Yes | Date the plan was written (YYYY-MM-DD) |
| `effort` | No | Estimated size of work |
| `tags` | No | Array of topic tags for filtering |

### Status Values

| Status | Meaning |
|--------|---------|
| `draft` | Outline only, not ready to implement |
| `planned` | Fully specified, ready to start |
| `in-progress` | Actively being worked on |
| `partial` | Some phases done, paused or waiting |
| `implemented` | All work complete, ready to archive |
| `archived` | Moved to `.plans-archive/` |
| `blocked` | Waiting on an external dependency |

### Priority Values

| Priority | Meaning |
|----------|---------|
| `p0` | Critical -- drop everything |
| `p1` | High -- do this sprint |
| `p2` | Medium -- next sprint or soon |
| `p3` | Low -- when time allows |

### Effort Values

| Effort | Rough Guide |
|--------|-------------|
| `small` | A few hours, single session |
| `medium` | 1-2 days, may span sessions |
| `large` | 3-5 days, multiple phases |
| `xlarge` | A week or more, needs decomposition |

## Plan Body Structure

After the frontmatter, a plan typically contains:

```markdown
# Title

## Goal
One-paragraph summary of what this achieves and why.

## Context
Background information, links to issues, prior discussion.

## Plan
### Phase 1: ...
Numbered steps or checklist items.

### Phase 2: ...
...

## Open Questions
Things still to be decided.
```

There is no rigid template -- adapt the structure to what the work needs. Small fixes might just have a Goal and a checklist. Large features benefit from phased breakdowns.

## Workflow

1. **Create a plan** before starting non-trivial work. Use `workflows:plan` in Claude Code or write one manually.
2. **Update status** as work progresses (`planned` -> `in-progress` -> `partial` -> `implemented`).
3. **Archive** when done: move the file to `.plans-archive/`.
4. **Icebox** ideas you want to keep but not act on: move to `.plans-icebox/`.

## Tips

- Keep plans short. A plan that takes longer to write than the work itself is too detailed.
- Use checklists (`- [ ]` / `- [x]`) within phases to track granular progress.
- Reference plans in commit messages or PR descriptions so reviewers have context.
- One plan per logical unit of work. If a plan has unrelated sub-tasks, split it.
