---
name: conventions-index
description: >-
  Scan docs/conventions/ and sync the conventions skill index. Use this skill
  whenever convention docs have been added, removed, or renamed, or when you
  suspect the /conventions skill index is out of date. Triggers on: "update
  conventions index", "sync conventions", "re-index conventions", "add new
  convention doc", or after creating/deleting any file in docs/conventions/.
---

# Conventions Index Updater

Keeps the `/conventions` skill's Convention Index in sync with the actual docs on disk.

## Why This Exists

The `/conventions` skill has a hand-maintained table mapping docs to categories. When someone adds a new convention doc to `docs/conventions/` but forgets to update the skill, Claude never learns about that convention. This skill closes that gap.

## How It Works

1. **Scan** — Glob `docs/conventions/**/*.md` and `docs/*.md` (top-level docs like `broadcasting.md` that the conventions skill references)
2. **Diff** — Compare the file list against every doc path referenced in `.claude/skills/conventions/SKILL.md`
3. **Report** — Print a clear summary:
   - New docs not in the index (with suggested category)
   - Index entries pointing to docs that no longer exist
   - Docs that exist and are already indexed (count only)
4. **Categorize new docs** — Read the first 20 lines of each new doc to determine the best category. Use these categories (matching the existing index sections):
   - Ruby & Rails Code
   - Testing (RSpec) — for anything under `docs/conventions/rspec/`
   - Turbo Streams & Broadcasting
   - Background Jobs
   - Admin Interface
   - Analytics & Tracking
   - Routes & Navigation
   - Database & Schema
   - AI & Prompts
   - Operations & Debugging
   - Email & Mailers
   - Payments
   - Views & UI
   - Plans & Workflow
   If a doc doesn't fit an existing category, create a new section for it.
5. **Update the SKILL.md** — Edit `.claude/skills/conventions/SKILL.md` to add missing docs and remove stale entries. Preserve the existing table format and section structure.
6. **Confirm** — Print the final summary of changes made.

## Output Format

```
Conventions Index Sync
======================
Scanned: 32 docs
Already indexed: 29
New (added to index): 3
  - docs/conventions/integrations/email.md → Email & Mailers
  - docs/conventions/frontend/page_titles.md → Views & UI
  - docs/conventions/integrations/payments.md → Payments
Stale (removed from index): 0

Updated .claude/skills/conventions/SKILL.md
```

## Important

- Do NOT rewrite the entire SKILL.md — use targeted edits to add/remove entries
- Preserve the "How to Use" section and all non-index content
- Keep the table format: `| \`docs/conventions/file.md\` | When to Read description |`
- When writing "When to Read" descriptions, be specific about the trigger (e.g., "Working with Stripe payments, checkout flow" not just "Payments")
