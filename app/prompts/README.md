# app/prompts — repo-versioned prompts (canonical)

Prompts in this directory are the **canonical prompt store** for this app.
They are plain ERB templates, versioned and reviewed like any other code —
a prompt change is a diff in a PR, testable in specs and evals.

PromptEngine (DB-managed prompts under `db/data/prompts/` + `rake prompts:*`)
remains available as an **optional secondary path** for prompts that business
stakeholders need to iterate at runtime without a deploy. See
`docs/ai/prompt_engine.md`.

## Conventions

- **One file per prompt.** A file is the user-message template for a single
  purpose. System prompts stay with the caller (a short constant on the
  capability service) or in a sibling file when they grow.
- **Naming is purpose-aligned.** The path mirrors the AiCall `purpose` that the
  call site records: `app/prompts/ai/summarize.text.erb` backs purpose
  `"summarize"` via `Ai::Summarize`; `app/prompts/app_demo/greeting.text.erb`
  backs `"app_demo.greeting"`. Extension is always `.text.erb`.
- **Variables are ERB locals**, rendered strictly through `Ai::Prompt`:

  ```ruby
  Ai::Prompt.render("ai/summarize", text: long_text, max_words: 100)
  ```

  Unknown prompt names raise `Ai::Prompt::UnknownPromptError` (listing the
  available prompts); a template referencing a variable you didn't pass raises
  `Ai::Prompt::MissingVariableError` naming the variable. Never interpolate
  user input into the template file itself — pass it as a variable.
- **Every prompt that matters gets an eval.** Fixture-based structural evals
  live in `spec/evals/` — see `docs/patterns/llm-evals.md`.

## Adding a prompt

1. Create `app/prompts/<area>/<name>.text.erb` with `<%= variable %>` slots.
2. Render it via `Ai::Prompt.render("<area>/<name>", ...)` from a capability
   service (see `docs/patterns/ai-capability.md` and `Ai::Summarize`).
3. Record a matching ledger purpose on the client call.
4. Add an eval fixture in `spec/evals/fixtures/` when the prompt matters.

## Current prompts

| Prompt | Caller | Ledger purpose |
|---|---|---|
| `ai/summarize.text.erb` | `Ai::Summarize` | `summarize` |
| `app_demo/greeting.text.erb` | `AppDemo::AiAskJob` | `app_demo.greeting` |
