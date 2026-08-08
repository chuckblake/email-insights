---
name: plans-sweep
description: >-
  Housekeeping sweep of plans/ directory — verifies implementation status against
  actual code, archives completed plans, iceboxes stale plans, and keeps the plans
  directory reflective of real work status. Use when the user says "sweep plans",
  "clean up plans", "check plan status", "verify plans", "plans housekeeping",
  "archive done plans", "what plans are finished", or wants to reconcile what's in
  plans/ with what's actually been built. Also use when user invokes verify-plan
  (this replaces that skill). Triggers on any request to audit, triage, or tidy
  the plans/ directory.
argument-hint: "[plan name, path, concept, or blank for full sweep]"
---

# Plans Sweep

Verify plan implementation status against the codebase, then take action: archive what's done, icebox what's stale, and surface what's ambiguous for quick human decisions.

<target_plans> #$ARGUMENTS </target_plans>

## Step 1: Resolve Identity

Get the current user's name for metadata fields:

```bash
git config user.name
```

Store this — you'll write it into `last_reviewed_by` and use it for any `created_by` fields that are missing.

Also capture the current branch and keep it for the sweep artifact:

```bash
git branch --show-current
```

## Step 2: Determine Scope

Parse the `<target_plans>` tag above to figure out what to sweep.

**If empty** → full sweep of everything in `plans/` (files and subdirectories).

**If a file path or name** → find the matching plan:
1. Try exact match: `plans/<argument>.md` or `plans/<argument>`
2. Try glob: `plans/*<argument>*`
3. Try grep across plan titles in frontmatter

**If a concept/description** → grep plan files for keyword matches in titles and body text, then confirm with user if multiple matches.

**If a directory** → sweep all plans in that directory (e.g., `plans/email-ingestion/`).

If you can't resolve the target, ask: "I couldn't find a plan matching that. Can you give me the filename or describe the feature?"

## Step 3: Quick Wins First

Before doing any code verification, scan for low-hanging fruit that doesn't need analysis:

### Already-implemented plans still in plans/
Scan frontmatter for `status: implemented` in any plan file still in `plans/`. These should have been archived already.

For each one found, ask: "**[plan title]** is marked `implemented` but still in plans/. Archive it now?"

If user says yes, move it immediately (Step 6 archival process).

### Legacy frontmatter migration
While reading plans, if you encounter `date:` instead of `created:` in frontmatter, silently rename it to `created:` with a targeted file edit. No need to ask — this is a schema migration.

Also check for missing `created_by:` — if absent and the plan is tracked in git, try `git log --diff-filter=A --format='%an' -- <plan-path>` to get the original author and add it.

## Step 4: Verify Implementation (Parallel)

For each plan that needs verification (status is not `implemented` or `archived`), launch parallel verification agents.

### Batch size
- **1-5 plans**: launch all agents at once
- **6-15 plans**: launch in batches of 5
- **16+ plans**: inform the user there's a large backlog and propose chunking (e.g., "You have 23 active plans. Want me to sweep them all, or focus on a specific sprint/tag first?")

### Agent prompt template

Launch background agents or sub-agents available in the current environment with this prompt (one per plan):

```
You are verifying whether a plan has been implemented in the codebase.

**Plan file**: [PLAN_PATH]
**Project root**: the current repository root (run `git rev-parse --show-toplevel` if unsure)

**Steps**:

1. Read the plan file completely
2. Extract implementation markers:
   - **Explicit**: file paths, route definitions, class/method names, migration details, column names mentioned in the plan
   - **Implicit**: feature keywords, UI elements, acceptance criteria described in the plan
3. Verify each marker against the codebase:

   **Level 1 — Explicit Code References (90-100% confidence)**
   For each file path mentioned: use repo file search to check existence, then read the file to verify content matches intent.
   For each route mentioned: search `config/routes.rb` for the pattern, then check the controller and action.
   If all explicit markers found and match → report HIGH confidence.

   **Level 2 — Test Coverage (70-90% confidence)**
   Search for specs matching feature keywords. Read matching spec files.
   If comprehensive specs exist → report MEDIUM-HIGH confidence.

   **Level 3 — Route & Controller Analysis (50-70% confidence)**
   Search `config/routes.rb` for related endpoints. Check controllers exist.
   If matching routes/controllers found → report MEDIUM confidence.

   **Level 4 — Model/View Scan (20-50% confidence)**
   Search models for relevant classes/concerns. Search views for related partials.
   If some evidence found → report LOW confidence.

4. Check staleness: look at the plan's `created` date. If older than 2 weeks from today and confidence is below 50%, flag as stale candidate for iceboxing.

**Return this exact format**:
```
Plan: [filename]
Title: [plan title from frontmatter]
Status: [IMPLEMENTED / PARTIAL / NOT IMPLEMENTED / STALE]
Confidence: [X]%
Created: [date from frontmatter]
Stale: [yes/no — older than 2 weeks with <50% evidence]
Evidence:
- [marker]: [found/missing] — [brief note]
Missing:
- [what wasn't found]
Summary: [1-2 sentence sweep note]
```

Do NOT edit any files or move anything. Report findings only — the parent will aggregate and take action.
```

### Multi-part plans (subdirectories)

For plans in subdirectories (e.g., `plans/email-ingestion/`):
1. Read the overview/index file if one exists (e.g., `00-overview.md`, `README.md`, or the first file)
2. List all plan files in the directory
3. Launch one agent per file, all in parallel
4. Overall confidence = lowest confidence across all parts (weakest link determines the whole)

## Step 5: Aggregate Results & Take Action

Collect all agent results and sort into tiers:

### Tier 1: Confirmed Implemented (95%+ confidence)

For each plan, execute the full archival sequence:

**5a.** Update frontmatter with a targeted file edit:
```yaml
status: implemented
implemented: [today's date]
last_reviewed_at: [today's date]
last_reviewed_by: [git user name]
sweep_confidence: [confidence %]
sweep_notes: "[summary from agent]"
```

**5b.** Move to archive:
```bash
mkdir -p .plans-archive
mv plans/[filename] .plans-archive/
# For subdirectories:
mv plans/[dirname] .plans-archive/
```

**5c.** Verify the move succeeded:
```bash
ls .plans-archive/[filename] && echo "Archived successfully"
```

Report:
```
Archived: [plan title] (98% confidence)
  Evidence: [brief summary]
```

### Tier 2: Ambiguous (50-94% confidence)

Batch these into groups of 3-4 and present them to the user directly. Include enough context for quick decisions:

```
These plans show partial implementation. Quick decisions needed:

1. **[Plan Title]** (72% confidence)
   Found: StartupsController with index/show, routes configured
   Missing: No specs, empty state partial not found
   → Archive / Keep Active / Icebox?

2. **[Plan Title]** (61% confidence)
   Found: Model exists with correct columns
   Missing: No controller, no views, no routes
   → Archive / Keep Active / Icebox?

3. **[Plan Title]** (55% confidence)
   Found: Related migration ran
   Missing: Most code references not found
   → Archive / Keep Active / Icebox?
```

For each user decision:
- **Archive**: run the Tier 1 archival sequence
- **Keep Active**: update sweep metadata only (last_reviewed_at, sweep_confidence, sweep_notes)
- **Icebox**: update frontmatter with `status: icebox`, `iceboxed: [today]`, then `mv plans/[file] .plans-icebox/`

### Tier 3: Not Implemented (<50% confidence)

Update sweep metadata only and report:
```
Not implemented: [plan title] (23% confidence)
  Searched for: [what you looked for]
  Found: [minimal evidence if any]
```

### Tier 4: Stale (>2 weeks old, <50% evidence)

Only flag these when running a full sweep OR when the specific plan being swept is stale. Ask the user:

```
These plans are over 2 weeks old with little implementation evidence.
Consider iceboxing?

1. **[Plan Title]** — created [date], 12% confidence
2. **[Plan Title]** — created [date], 0% confidence

Icebox these? (yes to all / pick individually / skip)
```

If user says icebox:
- Update frontmatter: `status: icebox`, `iceboxed: [today]`
- Move: `mv plans/[file] .plans-icebox/`

## Step 6: Summary Report

After all actions are taken, give a concise summary:

```
Plans Sweep Complete

Archived: 3 plans
  - feat-admin-company-updates.md (98%)
  - feat-companies-interface.md (95%)
  - fix-session-expiry-bug.md (97%)

Iceboxed: 1 plan
  - feature-portfolio-management-ui.md (stale, 8%)

Kept Active: 2 plans
  - refactor-domain-model.md (72%, user chose to keep)
  - feature-error-recovery.md (draft, not verified)

Not Implemented: 4 plans
  - [list with brief notes]

Plans directory: 6 active plans remaining (was 10)
```

## Step 7: Write Sweep Artifact (Required)

Always write a sweep summary file under `docs/sweeps/` for every sweep run.

### Filename format (required)

Use:

`YYYY-MM-DD-N-summary.md`

Where:
- `YYYY-MM-DD` = sweep run date
- `N` = per-day sequence number starting at 1 (so multiple sweeps in one day are unique)

Example shell flow:

```bash
today=$(date +%F)
mkdir -p docs/sweeps
max_n=$(find docs/sweeps -maxdepth 1 -type f -name "${today}-*-summary.md" \
  | sed -E 's#.*-([0-9]+)-summary\.md#\1#' \
  | sort -n \
  | tail -1)
[ -z "$max_n" ] && max_n=0
n=$((max_n + 1))
summary_path="docs/sweeps/${today}-${n}-summary.md"
```

### Required sections in the artifact

1. **Sweep Request and Why**
   - Quote or paraphrase the user instruction that defined scope (for example: “last 3 days of commits only”).
   - State why that scope was applied.
2. **Branch**
   - Include the exact branch name from `git branch --show-current`.
3. **Resolved Scope**
   - Describe what was included/excluded (files, directories, commit window, etc.).
4. **Actions Taken**
   - Archived, iceboxed, kept active, and metadata-only updates.
5. **Current State (Swept Set)**
   - Status counts and concise list of remaining plans from the swept set.
6. **Unknown / Not Swept**
   - Explicitly list what was not reviewed due to scope and call out that their status remains unknown for this sweep.

This file is mandatory even for partial or narrowly scoped sweeps.

## Important Behaviors

**Action is mandatory.** Reporting without action for 95%+ plans or without interviewing for 50-94% plans is a failure. The pre-return checklist:
- [ ] 95%+: edited frontmatter, ran mv, verified move
- [ ] 50-94%: asked the user directly to resolve ambiguous plans in batches
- [ ] Stale: asked about iceboxing (full sweep only)
- [ ] <50%: explained what was searched for
- [ ] All swept plans: updated last_reviewed_at, last_reviewed_by, sweep_confidence, sweep_notes
- [ ] Wrote `docs/sweeps/YYYY-MM-DD-N-summary.md` with scope rationale, branch, swept state, and unknown/not-swept recap

If any applicable checkbox is incomplete, finish that action before returning.

**Don't over-verify drafts.** Plans with `status: draft` are outlines — they're not expected to be implemented. Note them in the report but don't waste verification effort on them. Do check if they're stale though.

**Subdirectory confidence is weakest-link.** A multi-part plan is only as done as its least-done part.

**Legacy migration is silent.** Rename `date:` → `created:` without asking. Add missing `created_by:` from git history without asking. These are schema normalization, not content changes.
