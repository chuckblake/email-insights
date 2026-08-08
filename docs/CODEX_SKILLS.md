---
title: "Codex Skills"
description: "How Codex repo skills are structured, invoked, and maintained in generated apps"
category: workflow
applies_to: [codex, skills, agents, agents_skills, repo_skills]
last_updated: 2026-04-14
---

# Codex Skills

## Overview

This app includes a Codex-native skill layer in `.agents/skills/`, separate from the Claude layer in `.claude/skills/`.

The split keeps workflows explicit:

- Claude layer for Claude-specific slash-command behavior
- Codex layer for Codex-native workflows and conventions

## Source of Truth

- Codex skills: `.agents/skills/`
- Claude skills: `.claude/skills/`
- Codex instructions: `AGENTS.md`
- Claude instructions: `CLAUDE.md`

## Skill Inventory

This template includes **22 Codex skills**.

When generating apps:

- **19 skills are included by default**
- **3 Innovent-only skills** are included in the Innovent profile:
  - `asana-sync`
  - `write-user-docs`
  - `admin-docs-generator`

## Invocation Model

Use Codex skill names (not Claude slash commands).

Common names:

- `conventions`
- `conventions-*`
- `system-docs`
- `agent-rspec`
- `plans-sweep`
- `rails-worktree`
- `rails-view-variations`
- `browser-test`

## Recommended Workflow In Codex

### Planning

Write structured plans into `plans/` following `docs/plans.md` (YAML frontmatter,
`{type}-{description}.md` naming). Load `conventions` first. (In the Claude Code layer
this is orchestrated by the global `cb:*` workflow skills; Codex follows the same plan
conventions manually.)

### Execution

Execute approved plans with `conventions` loaded; keep the plan's status frontmatter
current as work progresses.

### Docs and subsystem context

Use `system-docs` for architecture context from `docs/`.

### Testing

Use `agent-rspec` for test workflow and execution guidance instead of ad-hoc RSpec command choices.

## Maintenance Rules

- Keep `.claude/skills/` unchanged unless you intentionally mean to update the Claude layer.
- Keep `.agents/skills/` Codex-focused.
- Update this doc whenever skill inventory or workflow expectations change.
