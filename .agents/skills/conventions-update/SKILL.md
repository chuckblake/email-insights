---
name: conventions-update
description: Update or create convention docs in the current project's docs/conventions/. Takes a file path to an existing convention doc and changes to make, or arbitrary text describing a new convention or rule change. Figures out which existing doc to update or creates a new one, matching the style and structure of existing convention docs. Runs conventions-index afterward if a new doc was created. Triggers on "update convention", "add convention", "new convention", "change convention", "convention update", "add a rule", "we decided that", "from now on we should", or when the user describes a pattern they want documented.
---

# Update or Create Convention Docs

Modify an existing convention doc or create a new one in the current project's `docs/conventions/`.

## Determine Intent

The user provides one of:

| Input | What to do |
|-------|-----------|
| **File path + changes** — "update `docs/conventions/architecture/coding_patterns.md` to add Result object pattern" | Read the file, make the specific changes |
| **Topic + rule** — "we decided all service objects use Result objects" | Find the best existing doc to add this to, or create a new doc if none fits |
| **New convention area** — "create a convention doc for WebSocket usage" | Create a new doc in `docs/conventions/` |
| **Arbitrary text / paste** — a block of text or notes about a convention | Parse the intent, find or create the right doc |

If ambiguous, ask the user before proceeding:
> "This sounds like it belongs in `docs/conventions/architecture/coding_patterns.md` under the service objects section. Should I add it there, or create a separate doc?"

## Step 1: Read Existing Conventions

Before making any changes:

1. If updating an existing file, read it in full to understand its structure, voice, and organization
2. If creating a new doc, read 2-3 existing convention docs to match the style:
   - Use `docs/conventions/architecture/coding_patterns.md` as a reference for structure
   - Match the heading levels, example format, and rule phrasing
   - Convention docs MUST be prescriptive ("Always...", "Never...", "Use X when...") not descriptive

## Step 2: Make the Change

### Updating an existing doc

- Find the right section within the doc (or create a new section if needed)
- Match the existing formatting — if rules use bullet points, use bullet points; if they use tables, use tables
- Include a code example when the convention involves code patterns
- Don't reorganize or rewrite existing content — add to it

### Creating a new doc

Follow this structure (adapted from existing convention docs):

```markdown
# [Convention Area]

[1-2 sentence overview of what this convention covers and why it exists]

## Rules

- **Rule 1** — explanation with rationale
- **Rule 2** — explanation with rationale

## Patterns

### [Pattern Name]

[When to use this pattern]

```ruby
# Good
class ExampleService
  # ...
end

# Bad — don't do this
class BadExample
  # ...
end
`` `

## Anti-patterns

- Don't [common mistake] — because [reason]
```

Adjust the structure to fit the content. Not every doc needs all sections. Keep it practical — rules and examples over theory.

## Step 3: Confirm Changes

Print what was changed:

```
Convention Updated
==================
File: docs/conventions/architecture/coding_patterns.md
Action: Added Result object pattern to "Service Objects" section

Changes:
  + Added rule: "Service objects must return Result objects"
  + Added code example showing Result struct usage
  + Added anti-pattern: bare raise in service objects
```

Or for new docs:

```
Convention Created
==================
File: docs/conventions/websocket_patterns.md
Sections: Rules (4), Patterns (2), Anti-patterns (2)

New doc follows the structure of existing convention docs.
```

## Step 4: Sync Index (new docs only)

If a new convention doc was created, run the `/conventions-index` skill to add it to the Convention Index. If an existing doc was updated, the index doesn't need changes.

## Important

- **Match existing style** — read existing docs before writing. Convention docs should feel like they were written by the same author.
- **Be prescriptive** — conventions tell people what to do, not what the codebase currently does. Use "Always", "Never", "Prefer", "Use X when Y".
- **Include examples** — every rule about code should have a code example showing the right way (and ideally the wrong way).
- **Don't over-document** — a convention doc with 3 clear rules beats one with 20 vague guidelines.
