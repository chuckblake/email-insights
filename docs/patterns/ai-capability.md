---
title: "Pattern: AI Capability"
description: "The flagship recipe for shipping a production AI feature: capability service object + repo prompt + AiCall ledger + budget + eval"
category: pattern
status: KERNEL   # shipped with the template — this doc is the recipe for extending it
applies_to: [ai, llm, service-objects]
last_updated: 2026-07-19
---

# Pattern: AI Capability

The standard shape for any production AI feature in this app. Worked example
throughout: `Ai::Summarize` (`app/services/ai/summarize.rb`) — copy it, rename
it, replace the prompt.

## When to use / when not to

- Any user-facing or pipeline AI feature beyond a throwaway console one-liner:
  summarization, classification, extraction, generation, enrichment.
- You want cost attribution per account, budget enforcement, and an eval from
  day one — this pattern gives you all three for free because they live in the
  client layer and the harness, not in your feature code.
- NOT for: multi-turn chat UIs (see `docs/patterns/ai-streaming.md`) or
  demo/exploration code (use `Ai::Client.ask` directly).

## Data model

One table backs every capability — no per-feature tables needed:

- **`ai_calls`** (model `AiCall`) — the ledger. One row per provider dispatch,
  success and failure alike: `account` (nullable), `user` (nullable),
  `provider`, `model`, `purpose` (e.g. `"summarize"`), `input_tokens`,
  `output_tokens`, `latency_ms`, `cost_micro_usd` (bigint micro-USD — integer
  money), `status` enum (`succeeded`/`failed`), `error_class`, `metadata`
  jsonb. Indexed on `[account_id, created_at]` (budget queries) and `purpose`
  (per-feature reporting). Rows are written by `Ai::Instrumentation`
  automatically; your capability never touches `AiCall` directly.
- If the capability produces something worth keeping (a stored summary, an
  analysis), persist that on YOUR domain model — the ledger is telemetry, not
  storage.

## Dependencies

- `Ai::Client` — the only way to reach a provider (`docs/ai/overview.md`).
- `Ai::Prompt` — strict renderer for repo prompts in `app/prompts/`
  (`app/prompts/README.md`).
- `Ai::Instrumentation` / `Ai::Budget` / `Ai::Pricing` — already prepended
  onto every client adapter; you get them by passing `account:`/`user:`/
  `purpose:` to the factory.
- `config/initializers/ai.rb` — optional monthly budget cap.

## Bonding

How the capability attaches to the rest of the app:

- **Account/user attribution** — pass the tenant through the factory
  (`account:`, `user:`); the ledger resolves `user.account` when only a user
  is given. This is what makes the budget guard and per-account cost reporting
  work — an unattributed call is invisible to both.
- **Purpose ↔ prompt name** — the ledger `purpose` and the prompt path are
  aligned by convention: purpose `"summarize"` ↔ `app/prompts/ai/summarize.text.erb`.
  Grep either one and you find the other.
- **Error boundary** — the capability returns a `Result`; `Ai::Error` never
  escapes it. Callers (jobs, controllers) branch on `result.success?`. Jobs
  that call capabilities in a loop may still want `retry_on Ai::RateLimitError`
  by re-raising `result.error` — pick one boundary, not both.

## Steps

Using `Ai::Summarize` as the template:

1. **Write the prompt file** — `app/prompts/<area>/<name>.text.erb`, variables
   as ERB locals:

   ```erb
   Summarize the following text in at most <%= max_words %> words.
   ...
   <%= text %>
   ```

2. **Write the capability service** — a PORO under `app/services/ai/` (or your
   feature namespace) with `.call(...)` returning a `Result`:

   ```ruby
   class Ai::Summarize
     MODEL = "claude-haiku-4-5"
     PURPOSE = "summarize"
     SYSTEM_PROMPT = "You are a precise summarizer. ..."

     Result = Data.define(:summary, :error) do
       def success? = error.nil?
       def failure? = !success?
     end

     def self.call(text:, account: nil, user: nil, max_words: DEFAULT_MAX_WORDS)
       new(...).call
     end

     def call
       raise Ai::InvalidRequestError, "text is required" if @text.blank?

       Result.new(summary: client.ask(prompt_text).to_s.strip, error: nil)
     rescue Ai::Error => e
       Rails.logger.error "[Ai::Summarize] #{e.class}: #{e.message}"
       Result.new(summary: nil, error: e)
     end

     private

     def client
       Ai::Client.from_rubyllm(
         model: MODEL, system_prompt: SYSTEM_PROMPT,
         account: account, user: user, purpose: PURPOSE
       )
     end

     def prompt_text
       Ai::Prompt.render("ai/summarize", text: @text, max_words: max_words)
     end
   end
   ```

   The `account:`/`user:`/`purpose:` kwargs are the whole integration: they
   make the client layer write the AiCall row and enforce `Ai::Budget` —
   nothing else to wire.

3. **Ledger + budget: nothing to do.** Every dispatch writes an `AiCall`
   (success AND failure, with latency, tokens, and list-price cost where the
   provider reported usage). If the account is over its monthly cap the client
   raises `Ai::BudgetExceededError` before dispatch — your rescue turns it
   into a failure `Result`.

4. **Streaming variant (optional)** — if the capability streams into a UI,
   drive it from a job with the `AiStreamable` concern instead of `.ask`. See
   `docs/patterns/ai-streaming.md`.

5. **Eval fixture** — add `spec/evals/fixtures/<purpose>/*.yml` with `input`,
   `max_words`-style bounds, and `must_mention` terms, plus (or extending) an
   eval spec in `spec/evals/`. See `docs/patterns/llm-evals.md`.

6. **Call it** from a job or controller:

   ```ruby
   result = Ai::Summarize.call(text: article.body, account: article.account, user: Current.user)
   if result.success?
     article.update!(summary: result.summary)
   else
     # result.error is an Ai::Error — budget, rate limit, timeout, ...
   end
   ```

## Tests

Mirror `spec/services/ai/summarize_spec.rb`:

- **Unit** — mock at the `Ai::Client` level (never provider gems): stub
  `from_rubyllm` to return an `instance_double(Ai::Clients::RubyLLM)`.
  Assert: success result (stripped output), prompt rendered with the right
  variables, factory called with `purpose:`/`account:`/`user:`, failure
  result on `Ai::Error`, blank-input failure without dispatch.
- **Integration** — one `:vcr, :integration`-tagged example making a real call
  (skipped without credentials), matching `spec/services/ai/integration_spec.rb`.
- **Ledger/budget behavior** is already covered by
  `spec/services/ai/instrumentation_spec.rb` and `spec/services/ai/budget_spec.rb`
  — don't re-test it per capability.
- **Eval** — structural quality assertions in `spec/evals/` (excluded from
  default runs).

## Gotchas

- **Never call provider gems directly** — instrumentation, budget, and error
  mapping all live in the `Ai::Client` adapters. A direct `RubyLLM.chat` call
  is invisible to the ledger and the budget.
- **Cost is list-price arithmetic, not provider truth.** `Ai::Pricing` has a
  CUSTOMIZE table; unknown models record `cost_micro_usd: nil` (never
  estimated) and therefore don't consume budget. Add prices for models you use.
- **The streaming demo path is not ledgered** — `AppDemo::AiStreamJob` drives
  `RubyLLM.chat` directly for chunk streaming, bypassing the adapters. Real
  streaming capabilities should record their own AiCall row or accept the gap
  consciously.
- **Budget raises before dispatch, only when an account is resolved.**
  Accountless calls are unlimited by design — attribute your calls.
- **Result objects mean callers must check.** Don't `.summary` without
  `.success?` — it's `nil` on failure.
- **Don't interpolate user input into the prompt FILE** — pass it as an ERB
  variable; `Ai::Prompt` renders strictly and raises on missing variables.

## Related patterns

- `docs/patterns/ai-streaming.md` — streaming variant via `AiStreamable`
- `docs/patterns/llm-evals.md` — the eval harness
- `docs/patterns/background-jobs.md` — calling capabilities from jobs
- `docs/ai/overview.md` — client layer, providers, error hierarchy
- `app/prompts/README.md` — repo prompt conventions
- `docs/conventions/integrations/ai.md` — AI coding conventions
