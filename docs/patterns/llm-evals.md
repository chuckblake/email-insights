---
title: "Pattern: LLM Evals"
description: "Fixture-based structural evals for prompts — spec/evals harness, exclusion from default runs, CI posture"
category: pattern
status: KERNEL   # shipped with the template — this doc is the recipe for extending it
applies_to: [ai, llm, testing, prompts]
last_updated: 2026-07-19
---

# Pattern: LLM Evals

Specs are for code; evals are for prompts. An eval runs a real model against
fixed inputs and asserts STRUCTURAL properties of the output — never exact
matches. The harness lives in `spec/evals/`; the worked example is
`spec/evals/summarize_eval_spec.rb` for the `ai/summarize` prompt.

## When to use / when not to

- **Any prompt that matters gets an eval** — a prompt whose regression a user
  would notice (a capability from `docs/patterns/ai-capability.md`, a scoring
  or classification prompt, anything feeding persisted data).
- When editing an existing prompt: run its eval before and after — that diff
  is your review evidence.
- NOT for: exploratory prompts, demo cards, one-off console usage.

## Data model

None (no tables). The harness is files:

```
spec/evals/
├── eval_helper.rb              # fixture loading, word_count, key-skip helper
├── summarize_eval_spec.rb      # one eval spec per prompt/capability
└── fixtures/
    └── summarize/              # one dir per prompt, named for its purpose
        ├── postgres_upgrade.yml
        └── pricing_change.yml
```

Each fixture YAML carries the input plus the assertions' parameters:

```yaml
input: |
  On Tuesday the platform team completed the PostgreSQL 16 upgrade...
max_words: 60
must_mention:
  - PostgreSQL
  - upgrade
```

## Dependencies

- The capability under eval (e.g. `Ai::Summarize`) with real API credentials.
- VCR (`spec/support/vcr.rb`) — first run records cassettes; replays are free
  and deterministic. Delete `spec/cassettes/evals/` to re-record after a
  prompt change (a changed prompt = changed request body = cache miss, so
  re-recording is mandatory, not optional).
- `spec/support/tag_exclusions.rb` — the exclusion wiring (below).

## Bonding

- **Exclusion from default runs**: files under `spec/evals/` are auto-tagged
  `:ai_eval` via `define_derived_metadata`, and `filter_run_excluding ai_eval:`
  keeps them out of EVERY run — `rake spec`, `rake spec:all`, bare `bin/rspec`
  — unless `RUN_AI_EVALS=1`. (System specs use the rake `exclude_pattern`
  mechanism instead; evals need the stronger filter because `spec:all` must
  not silently spend API money.) Run them deliberately:

  ```bash
  RUN_AI_EVALS=1 bin/rspec spec/evals
  ```

- **Fixture dir ↔ ledger purpose ↔ prompt path** share a name: purpose
  `"summarize"` ↔ `app/prompts/ai/summarize.text.erb` ↔
  `spec/evals/fixtures/summarize/`.
- `eval_helper.rb` is required by eval specs via `require_relative` — it is
  deliberately NOT in `spec/support/` (which is auto-required for all runs).

## Steps

1. Create `spec/evals/fixtures/<purpose>/<case>.yml` with `input` and the
   structural expectations. Choose `must_mention` terms that are
   load-bearing and distinctive (proper nouns central to the input) — a
   faithful output cannot omit them, so they won't flake.
2. Write (or extend) the eval spec — iterate fixtures, one cassette per
   fixture:

   ```ruby
   require "rails_helper"
   require_relative "eval_helper"

   RSpec.describe "MyCapability eval", :ai_eval, :vcr do
     before { skip_without_key([:llm, :anthropic]) }

     it "meets structural bounds for each fixture" do
       eval_fixtures("my_purpose").each do |fixture|
         VCR.use_cassette("evals/my_purpose/#{fixture['fixture_name']}") do
           result = MyCapability.call(text: fixture["input"], ...)

           aggregate_failures "fixture #{fixture['fixture_name']}" do
             expect(result).to be_success
             expect(word_count(result.output)).to be_between(1, upper_bound)
             fixture["must_mention"].each { |t| expect(result.output.downcase).to include(t.downcase) }
           end
         end
       end
     end
   end
   ```

3. Record: `RUN_AI_EVALS=1 bin/rspec spec/evals` with real credentials —
   commit the cassettes alongside the fixtures.
4. On every prompt edit: delete that prompt's cassettes, re-run, review the
   new outputs in the cassette diff.

## Assertion menu

Structural properties that work (pick 2–3 per fixture):

| Assertion | Example |
|---|---|
| Length bounds | `word_count` between 1 and 1.5× the requested cap |
| Must-mention terms | distinctive entities from the input appear |
| Must-NOT-mention | no "As an AI", no preamble phrases you prompted away |
| Shape | parses via `Ai::ResponseParser`, required keys present |
| Enum membership | classification output is one of the allowed labels |

Never assert exact output — model updates make byte-equality permanently red.

## CI wiring — deferred

CI does not run evals today; the corpus is one prompt and the cost/flake
budget isn't worth a pipeline stage yet. **Revisit when the prompt corpus
grows** (rule of thumb: 3+ prompts with evals, or the first eval-caught
regression). When ready:

1. Add a rake task: `RSpec::Core::RakeTask.new("spec:evals") { |t| t.pattern = "spec/evals/**/*_spec.rb" }`
   with `RUN_AI_EVALS=1` in its env.
2. Run it as a separate, non-blocking CI job (nightly or on `app/prompts/**`
   changes only), replaying committed cassettes — no API keys in CI.
3. Only re-record cassettes locally, where a human reviews output diffs.

## Gotchas

- **Cassettes make evals deterministic but stale** — a green eval on old
  cassettes says nothing about today's model. Re-record when it matters.
- **`rake spec:all` will LOAD (not run) eval files** — keep eval specs free
  of constant references at file scope (the summarize eval guards
  `Ai::Summarize` behind a rescue for `--skip-ai-system` apps).
- **Weak `must_mention` terms flake.** "pricing" might come back as
  "billing"; pick proper nouns.
- **One cassette per fixture** — a shared cassette makes fixture additions
  re-record everything.

## Related patterns

- `docs/patterns/ai-capability.md` — capabilities that evals cover
- `app/prompts/README.md` — repo prompt conventions
- `spec/services/ai/integration_spec.rb` — the VCR + key-skip pattern evals reuse
- `docs/conventions/testing/rspec/ai_integration_testing.md`
