---
name: conventions-operations
description: >-
  Load operations conventions before writing code. Invoke when writing bin scripts,
  rake tasks, initializers, configuration files, or debugging/production scripts.
  Triggers on: bin script, rake task, initializer, config, debugging, production
  console, deploy, setup script.
---

# Operations Conventions

Load these conventions before writing scripts, tasks, or configuration.

## Before Writing Code

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/operations/bin_scripts_and_tasks.md` | Bin scripts, rake tasks, automation |
| `docs/conventions/operations/debugging_and_prod_scripts.md` | Production console, debugging tools |
| `docs/conventions/operations/initializers_and_config.md` | Initializer patterns, configuration management |

## After Writing Code — Verify

- [ ] Bin scripts have proper shebang and executable permissions
- [ ] Rake tasks follow naming conventions
- [ ] Initializers follow the loading order and naming pattern
- [ ] Production scripts include safety checks and dry-run modes
- [ ] Configuration uses Rails credentials or environment variables (not hardcoded)

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/operations/[files you read]
```
