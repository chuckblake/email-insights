---
name: patterns
description: >-
  Load the pattern library before building a new feature. Invoke whenever the user
  says "add X", "build a feature", "new model", "scaffold", "implement <feature>",
  or any request that adds a new user-facing capability, table, or resource to the
  app. Consults docs/patterns/README.md for a matching recipe, loads the pattern
  doc plus bonding_rules.md before any scaffolding, checks open ADRs in
  docs/decisions/, and enforces the compounding rule: the pattern doc is updated
  or created in the same PR as the feature. Trigger keywords: feature, add, build,
  scaffold, new model, new resource, import, export, entitlement, plan gating,
  hierarchy, tasks, modal, slideout, search, inbound email, pattern, recipe.
argument-hint: "[feature being built, or blank to browse the index]"
---

# Pattern Library

Before scaffolding any new feature, ground the work in the pattern library. Patterns are executable recipes; `bonding_rules.md` is the contract; `docs/decisions/` records what's settled and what's open.

<target_feature> #$ARGUMENTS </target_feature>

<EXTREMELY_IMPORTANT>
**ALWAYS re-read the pattern docs with the Read tool before scaffolding, even if you read them earlier in this session.** If you cannot point to the Read tool output in your recent context, re-read.

**ALWAYS output this confirmation before writing any feature code:**

```
Patterns loaded:
  - docs/patterns/<matching-pattern>.md   (or: no matching pattern — will create one)
  - docs/patterns/bonding_rules.md
Open ADRs checked: <numbers touching this feature, or "none">
```
</EXTREMELY_IMPORTANT>

## Step 1: Match the feature against the index

Read `docs/patterns/README.md` and find the row matching `<target_feature>`. The status column decides what happens next:

| Status | What you do |
|--------|-------------|
| **KERNEL** | The machinery exists — read the pattern doc as a usage recipe and reuse it. Never rebuild kernel machinery. |
| **PATTERN** | Read the doc and execute its Steps section as your implementation checklist. |
| **GENERATOR** | Run the named generator, then verify output against the doc. |
| **SKIP** | Do not build — the doc names what to use instead. |
| **SOMEDAY** | The doc is a stub. Building this feature means promoting it: build from the sketch, then flesh the doc out to full PATTERN quality in the same PR. |
| *(no row)* | No pattern exists. Build the feature honoring bonding rules; if another app could plausibly want it, create the pattern doc from `docs/patterns/_template.md` in the same PR and add an index row. |

## Step 2: Load the contract

Read, with the Read tool:

1. The matching pattern doc (if any).
2. `docs/patterns/bonding_rules.md` — the ACTIVE rules (job idiom, schema rules, tenancy, service-object verbs, UI slots, minimum tests, docs-stay-true) are non-negotiable; ADOPTED-PENDING rules must not be faked with one-off substitutes.

## Step 3: Check open ADRs

Scan `docs/decisions/README.md` for **open** ADRs touching the feature (accounts/membership, authorization, subscriptions, feature flags, PII). Each open ADR states an invariant your PR must preserve. Never resolve an open ADR implicitly by shipping code that forecloses it — and never propose a stack change that an **accepted** ADR already settled without writing a superseding ADR.

## Step 4: Output the confirmation block, then build

Emit the "Patterns loaded:" block above, then proceed (via the normal planning/work flow — this skill complements `/conventions`, it does not replace it; conventions govern how the code is written, patterns govern what gets built).

## Step 5: Compound (same PR — not optional)

Before the PR is done:

- **Pattern followed?** Fix anything the recipe got wrong or missed — append earned gotchas.
- **Pattern created?** Fill `_template.md` completely and add the index row in `docs/patterns/README.md`.
- **SOMEDAY promoted?** Upgrade the stub to executable quality.
- **One pattern per PR** — if the work has sprawled across two pattern-sized features, split the branch.
