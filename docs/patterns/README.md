---
title: "Pattern Library"
description: "Executable-quality recipes for features an app might add — taxonomy, rules, and index"
category: pattern
applies_to: [patterns, features, scaffolding, recipes, architecture]
last_updated: 2026-07-19
---

# Pattern Library

Executable-quality recipes for features this app might add. Need X? Read the pattern, then scaffold. Each doc gives an agent everything required to build the feature correctly the first time: exact migrations, gem names, wiring steps, and the minimum test suite.

## How patterns differ from the other doc tiers

| Tier | Question it answers | Example |
|------|--------------------|---------|
| `docs/conventions/` | How is code written here? (always applies) | "Use `Filterable`, never inline WHERE chains" |
| `docs/` system docs | How does a shipped subsystem work? | "How SolidQueue queues are configured" |
| **`docs/patterns/`** | How do I add a feature that isn't built yet? | "How to add CSV import with error reports" |
| `docs/decisions/` | Why is the stack shaped this way? What's still open? | "Why Kaminari, not Pagy" |

A pattern doc is a recipe, not a reference. It assumes the kernel (what every generated app ships with), obeys [bonding_rules.md](bonding_rules.md), and follows the [_template.md](_template.md) skeleton.

## Taxonomy

Every candidate feature gets classified:

| Status | Meaning | Agent action |
|--------|---------|--------------|
| **KERNEL** | Already in every generated app | Reuse it. Never rebuild it. The pattern doc is a usage recipe. |
| **PATTERN** | Not built, but the recipe is proven | Read the doc, follow the Steps section, honor bonding rules. |
| **GENERATOR** | Pattern built by hand often enough to automate | Run the generator; the pattern doc documents what it produces. |
| **SKIP** | Deliberately not building, or covered elsewhere | Do not build. The doc says what to use instead. |

`SOMEDAY` marks a stub: the shape is sketched so future work starts oriented, but the recipe is not yet executable.

## Two rules that keep this library honest

1. **Generators are extracted from working code — never written speculatively.** A pattern is promoted to GENERATOR only after it has been built by hand (following the pattern doc) in at least one real app and the recipe survived contact. Until then it stays a PATTERN, at most marked *GENERATOR-candidate*.
2. **The compounding rule: feature built ⇒ pattern doc created or updated in the same PR.** If you build a feature a pattern covers, fix everything the recipe got wrong before the PR merges. If you build a feature no pattern covers and another app could plausibly want it, write the pattern doc from what you just shipped. Same PR, no exceptions — this mirrors the docs-stay-true critical rules in `CLAUDE.md`.

One pattern per PR: don't scaffold two pattern-sized features in one branch — bonding checks and doc updates get skipped when PRs sprawl.

## Index

| Pattern | Status | Summary |
|---------|--------|---------|
| [ai-capability.md](ai-capability.md) | PATTERN — flagship | Add an AI-backed capability: service object + repo prompt + `AiCall` ledger + budget + eval fixture (`Ai::Summarize` is the worked example) |
| [ai-streaming.md](ai-streaming.md) | PATTERN | Stream LLM output over Turbo Streams via the `AiStreamable` job concern |
| [background-jobs.md](background-jobs.md) | KERNEL | The job idiom: ids not objects, scoped re-find, idempotency, log tagging, SolidQueue wiring |
| [csv-import-export.md](csv-import-export.md) | PATTERN | Background CSV import with per-row error report, template download, streamed/emailed export |
| [entitlements.md](entitlements.md) | PATTERN | Plan features as data behind a single `Entitlement.allows?(account, :feature)` seam |
| [filtering-and-sorting.md](filtering-and-sorting.md) | SKIP (covered by kernel) | Filterable/Sortable/Searchable concerns + admin index idiom — use these, never a Filter-object layer |
| [hierarchy.md](hierarchy.md) | PATTERN — GENERATOR-candidate | Project/Task adjacency-list recipe: parent_id, status enum, position, counter caches, kanban-ready |
| [inbound-email.md](inbound-email.md) | SOMEDAY (stub) | Action Mailbox shape for reply-to-comment and email-in → LLM pipelines |
| [llm-evals.md](llm-evals.md) | PATTERN | Fixture-based evals for prompts that matter (`spec/evals/`, `RUN_AI_EVALS=1`); CI wiring deferred until the prompt corpus grows |
| [modals-and-slideouts.md](modals-and-slideouts.md) | KERNEL | Usage recipe for the existing modal / panel / slideout machinery — never build a second overlay system |
| [search-upgrade.md](search-upgrade.md) | SOMEDAY (stub) | Upgrade path from ILIKE `Searchable` to trigram → pg_search → hybrid pgvector |

## Adding a pattern doc

1. Copy [_template.md](_template.md).
2. Fill every section — a section you can't fill means the recipe isn't proven; mark the doc SOMEDAY instead.
3. Check the recipe against [bonding_rules.md](bonding_rules.md) and the open ADRs in `docs/decisions/`.
4. Add a row to the index table above, alphabetized.
