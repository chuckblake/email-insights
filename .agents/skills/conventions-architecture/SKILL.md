---
name: conventions-architecture
description: >-
  Load architecture and Ruby pattern conventions before writing code. Invoke when
  writing Ruby classes, service objects, concerns, modules, method design, error
  handling, rescue blocks, or refactoring existing code. Triggers on: service object,
  concern, module, extract, refactor, error handling, rescue, logging, POODR,
  single responsibility, dependency injection, or when designing class hierarchies.
---

# Architecture & Ruby Pattern Conventions

Load these conventions before writing any Ruby class, service object, concern, or when refactoring.

## Before Writing Code

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/architecture/architecture.md` | Application architecture, layering, dependency direction |
| `docs/conventions/architecture/coding_patterns.md` | Service objects, concerns, method naming, YAGNI decisions |
| `docs/conventions/architecture/concerns.md` | Writing and organizing ActiveSupport::Concern modules |
| `docs/conventions/architecture/refactoring.md` | When and how to refactor, extraction patterns |
| `docs/conventions/architecture/rescue_and_logging.md` | Error handling, logging, rescue blocks |

**Read only what's relevant to your task.** Don't load all 5 if you're just writing a rescue block.

## After Writing Code — Verify

- [ ] Service objects follow the single public method pattern
- [ ] Concerns are properly namespaced and self-contained
- [ ] Error handling uses the project's rescue/logging conventions (not bare `rescue`)
- [ ] Method naming follows project conventions
- [ ] No premature abstractions — YAGNI applied
- [ ] Dependencies flow in the correct direction per architecture.md

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/architecture/[files you read]
```
