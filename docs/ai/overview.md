---
title: "AI Architecture"
description: "Ai::Client service layer, provider abstraction, error hierarchy, and prompt system"
category: application
applies_to: [ai, llm, ruby-llm, anthropic, openai]
last_updated: 2026-03-26
---

# AI Architecture

The AI service layer provides a unified interface for LLM interactions. All AI calls go through `Ai::Client` — never use provider gems directly. Every dispatch is automatically recorded in the `AiCall` ledger and (when an account is attached) checked against the per-account monthly budget — see [Call Ledger & Budget](#call-ledger--budget).

## Quick Start

```ruby
# One-shot question (uses claude-haiku-4-5 by default)
answer = Ai::Client.ask("Summarize this text: #{text}")

# Attribute the call for the AiCall ledger + budget (account/user/purpose
# are accepted by every factory)
answer = Ai::Client.ask("Classify: #{text}", account: account, user: user, purpose: "classify")

# Capability service — the standard shape for production features
# (see docs/patterns/ai-capability.md)
result = Ai::Summarize.call(text: long_text, account: account, user: user)
result.summary if result.success?

# Repo prompt rendering (canonical prompt store — app/prompts/)
prompt = Ai::Prompt.render("ai/summarize", text: long_text, max_words: 100)

# Prompt class — the recommended path for any reusable AI interaction
prompt = MyFeature::Summarizer.new(text: input_text)
result = Ai::Client.from_prompt(prompt).ask

# Pick a provider and model (inline, no prompt class)
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5")
answer = client.ask("Explain quantum computing")

# PDF / document analysis (via RubyLLM — handles Anthropic models natively)
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5")
answer = client.ask("Analyze this document", with: pdf_url)

# Prompt caching — multiple prompts against the same source (90% token savings)
content = Ai::Client.cached_content(large_text, prompt: "Analyze for revenue metrics")
Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(content)

# PromptEngine integration
client = Ai::Client.from_prompt_engine("content-analysis", { profile: data }, provider: :ruby_llm)
answer = client.ask
```

## Providers

### RubyLLM (default)

The primary provider. Supports chat persistence, tools, and all major model vendors through a single gem.

```ruby
client = Ai::Client.from_rubyllm(
  model: "claude-sonnet-4-5",
  temperature: 0.7,
  system_prompt: "You are a helpful assistant",
  tools: [MyTool]
)
```

**Capabilities**: chat, tools, streaming (via RubyLLM), chat persistence (`new_chat` / `load_chat`), file attachments via `with:`.

**When to use**: Most AI features. Default choice.

### Anthropic SDK (Legacy -- prefer RubyLLM)

Direct Anthropic API access via the `anthropic` gem. **Legacy provider** -- RubyLLM handles Anthropic models, PDFs, and prompt caching natively. Do not use this for new code unless you need a provider-specific Anthropic feature not yet supported by RubyLLM.

```ruby
client = Ai::Client.from_anthropic(model: "claude-sonnet-4")
client.ask("Summarize", with: { url: "https://example.com/doc.pdf", cache: true })
```

**Limitations**: No chat persistence, no tools. Use RubyLLM for those.

### OpenAI HTTP

Lightweight HTTP client for OpenAI's API. No gem dependency — uses `Net::HTTP` directly.

```ruby
client = Ai::Client.from_openai(model: "gpt-4o", temperature: 0.5)
answer = client.ask("Generate a haiku")
```

**Capabilities**: single-turn ask, system prompts.

**Limitations**: No chat persistence, no tools, no file attachments. Also exposes `request` for raw API calls.

## Call Ledger & Budget

Every adapter `#ask` is wrapped by `Ai::Instrumentation` (prepended onto each `Ai::Clients` class):

- **`AiCall` ledger** — one row per dispatch, success AND failure: `provider`, `model`, `purpose`, `latency_ms`, `input_tokens`/`output_tokens` (from the provider response where available — recorded as nulls when absent, never estimated), `cost_micro_usd` (integer micro-USD, computed from actual usage x the list prices in `Ai::Pricing`; null for unpriced models), `status` (`succeeded`/`failed`), `error_class`, and optional `account`/`user` attribution. Ledger writes are non-fatal — a write failure is logged and never breaks the AI call.
- **`Ai::Budget`** — before dispatch, when the call resolves an account (explicit `account:` or via `user.account`), the account's current-calendar-month AiCall spend is compared against `Rails.application.config.x.ai.monthly_budget_micro_usd` (`config/initializers/ai.rb`; nil = unlimited). Over budget raises `Ai::BudgetExceededError` and records the blocked attempt as a failed AiCall.

```ruby
# Attribution flows through every factory:
Ai::Client.from_rubyllm(model: "claude-haiku-4-5", account: account, user: user, purpose: "summarize")

# Reporting:
AiCall.for_account(account).current_month.total_cost_usd
AiCall.where(purpose: "summarize").failed.count
```

Prompt classes carry attribution too: `Ai::Promptable` exposes `attr_accessor :account` (alongside `user`/`chat`) and a `purpose` DSL (defaults to the underscored class name).

**Not ledgered:** the streaming demo path (`AppDemo::AiStreamJob`) drives `RubyLLM.chat` directly and bypasses the adapters — see `docs/patterns/ai-streaming.md`.

## Error Hierarchy

All provider errors are mapped to a unified hierarchy under `Ai::Error`:

| Error Class | Meaning | Retryable? |
|---|---|---|
| `Ai::RateLimitError` | Provider rate limit hit | Yes (check `retry_after`) |
| `Ai::AuthenticationError` | Bad or missing API key | No |
| `Ai::BudgetExceededError` | Account over monthly AI budget | No (raise the cap or wait for next month) |
| `Ai::TimeoutError` | Request timed out | Yes |
| `Ai::ConnectionError` | Network or server error | Yes |
| `Ai::InvalidRequestError` | Bad request (400/422) | No (fix the request) |
| `Ai::ModelError` | Context length exceeded | No (reduce input) |
| `Ai::ExecutionError` | Generic execution failure | Maybe |
| `Ai::UnsupportedOperationError` | Feature not available on this provider | No |

All errors carry `original_error` for debugging. `RateLimitError` also has `retry_after` (seconds, from OpenAI's header).

```ruby
begin
  Ai::Client.ask(text)
rescue Ai::RateLimitError => e
  retry_after = e.retry_after || 60
  RetryJob.set(wait: retry_after.seconds).perform_later(...)
rescue Ai::AuthenticationError
  Rails.logger.error "AI credentials misconfigured"
  # Don't retry — fix credentials
end
```

## ResponseParser

Extracts structured JSON from LLM responses, which often include markdown wrapping or malformed JSON.

```ruby
parser = Ai::ResponseParser.new(
  required_keys: [:summary, :score],
  default_values: { score: 0 },
  strict: true            # raise on parse failure
)

result = parser.parse(llm_response)
# => { summary: "...", score: 85, response_format: "json" }
```

**Parse strategies** (tried in order):
1. Pure JSON
2. JSON inside markdown code block (` ```json ... ``` `)
3. Embedded JSON object in surrounding text
4. Repaired JSON (excess braces, truncated responses)
5. Fallback — wraps raw text under `fallback_key`

`parse` always returns a hash. `parse!` raises `ParseError` in strict mode if no JSON is found.

## Prompt System

### Repo Prompts (canonical)

The canonical prompt store is `app/prompts/` — one ERB file per prompt, versioned and reviewed like code, rendered strictly through `Ai::Prompt`:

```ruby
Ai::Prompt.render("ai/summarize", text: long_text, max_words: 100)
# unknown names raise Ai::Prompt::UnknownPromptError (listing available prompts)
# missing variables raise Ai::Prompt::MissingVariableError (naming the variable)
```

See `app/prompts/README.md` for conventions and `docs/patterns/ai-capability.md` for the full capability recipe. PromptEngine (below) remains the **optional secondary path** for prompts that stakeholders iterate at runtime without a deploy.

### Inline Prompts (simple one-offs)

Use the factory methods directly -- no prompt class needed:

```ruby
client = Ai::Client.from_rubyllm(
  model: "claude-haiku-4-5",
  system_prompt: "You extract keywords from text",
  temperature: 0.3
)
keywords = client.ask(user_text)
```

### Prompt Classes with `Ai::Promptable` (recommended for all reusable prompts)

Any reusable AI interaction should have a prompt class -- a PORO with `include Ai::Promptable`. The class-level DSL configures static settings; instance methods provide dynamic content.

```ruby
class MyFeature::ContentAnalysis
  include Ai::Promptable

  model "claude-sonnet-4-5"
  temperature 0.4

  def initialize(document:)
    @document = document
  end

  def system_prompt = "You are an expert content analyst..."
  def content = @document.text
end

# Usage
prompt = MyFeature::ContentAnalysis.new(document: doc)
result = Ai::Client.from_prompt(prompt).ask
```

**DSL options:** `model`, `temperature`, `provider`, `prompt_engine_slug`, `cache_content`

**Instance methods to override:** `system_prompt`, `content`, `tools`, `prompt_engine_variables`

**Multi-turn chat:** Set `prompt.user = current_user` or `prompt.chat = existing_chat` before calling `from_prompt`.

### PromptEngine Integration (DB-managed prompts — optional)

For prompts managed in the database via PromptEngine (the optional secondary path — repo prompts in `app/prompts/` are canonical), set `prompt_engine_slug` on a Promptable class. The system prompt and content are loaded from the database automatically:

```ruby
class MyFeature::Analysis
  include Ai::Promptable

  model "claude-sonnet-4-5"
  prompt_engine_slug "my-feature-analysis"

  def initialize(data:)
    @data = data
  end

  def prompt_engine_variables
    { data: @data.to_json }
  end
end
```

You can also use the direct factory for quick PromptEngine calls:

```ruby
client = Ai::Client.from_prompt_engine(
  "content-analysis",            # slug
  { profile: data, text: input }, # variables -- MUST use explicit {}
  provider: :ruby_llm
)
result = client.ask
```

See [PromptEngine doc](prompt_engine.md) for the YAML format and `RenderedPrompt` API.

### Prompt Caching with Promptable

For prompts that analyze large content across parallel jobs, combine `cache_content true` with an overridden `content` method:

```ruby
class Ai::Prompt::CategoryAnalysis
  include Ai::Promptable

  model "claude-sonnet-4-5"
  prompt_engine_slug "category-analysis"
  cache_content true

  def initialize(website_content:, category:)
    @website_content = website_content
    @category = category
  end

  # system_prompt -- automatic from PromptEngine
  def content
    Ai::Client.cached_content(@website_content, prompt: "Analyze #{@category}")
  end
end
```

## Prompt Caching

Anthropic's prompt caching reduces costs by ~90% when multiple prompts share the same large input content. The `Ai::Client.cached_content` helper wraps this in the standard client interface.

### How It Works

```ruby
# Build cached content: the large text gets cache_control, the prompt is the variable part
content = Ai::Client.cached_content(website_markdown, prompt: "Analyze for revenue metrics")
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5")
client.ask(content)

# For PDFs via URL
content = Ai::Client.cached_content(url: pdf_url, prompt: "Extract team information")
client.ask(content)
```

### Cost Model

| Request | Cost | What Happens |
|---------|------|-------------|
| First call | 1.25x normal | Cache WRITE — content stored for 5 minutes |
| Subsequent calls (same prefix) | 0.1x normal | Cache READ — 90% savings |

### When to Use

- **Parallel category analysis**: 8 prompts analyzing the same website content
- **Multi-section extraction**: 5+ prompts extracting different data from the same PDF
- **Any pattern** where N > 1 prompts share the same source content

### Architecture Pattern (Parallel Jobs)

```ruby
# Orchestrator generates shared content, enqueues parallel jobs.
# SolidQueue does not ship a batches API — track completion with a counter
# row and let the last child enqueue the finalizer (see
# docs/conventions/integrations/solid_queue_patterns.md).
class OrchestratorJob < ApplicationJob
  def perform(resource_id)
    content = fetch_large_content(resource_id)
    store_content(resource_id, content)

    resource = Resource.find(resource_id)
    resource.update!(pipeline_total: categories.size, pipeline_completed: 0)

    categories.each { |cat| CategoryJob.perform_later(resource_id, cat) }
  end
end

# Each category job builds cached_content with the SAME prefix
class CategoryJob < ApplicationJob
  def perform(resource_id, category)
    content = load_stored_content(resource_id)
    cached = Ai::Client.cached_content(content, prompt: "Analyze #{category}...")
    result = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(cached)
  end
end
```

The first `CategoryJob` to execute writes the cache. The remaining jobs get cache hits as long as they execute within 5 minutes and use the exact same content prefix.

### Under the Hood

`cached_content` pairs text or an HTTP(S) PDF attachment with a question. The RubyLLM 2 adapter stages the source as a user message, marks it with `cache_until_here` for Anthropic models, and asks the question once. Other providers get the same messages without the cache marker.

## Chat Persistence

RubyLLM 2 uses the app’s `Chat` and `Message` models and manages its own model registry, tool calls and usage records. The upgrade migrates existing conversations in place. Back up the database before upgrading and drain old chat writers before the migration. Restoring the old schema requires a backup.

```ruby
# Start a new persisted chat
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5", user: current_user)
chat = client.new_chat          # creates Chat record
chat.ask("Hello")
chat.ask("Follow up question")  # conversation context preserved

# Resume an existing chat
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5", chat: existing_chat)
chat = client.new_chat          # returns the existing record
chat.ask("Continue our conversation")
```

## Credentials

API keys are stored in Rails encrypted credentials under the `llm` namespace:

```yaml
# config/credentials.yml.enc
llm:
  anthropic: sk-ant-...
  openai: sk-...
```

RubyLLM reads its configuration from `config/initializers/ruby_llm.rb`, which also pulls from credentials.

Missing keys raise `Ai::AuthenticationError` at client initialization — not at call time.

## File Structure

```
app/prompts/                     # CANONICAL prompt store (repo-versioned ERB)
├── README.md                    # Conventions
├── ai/summarize.text.erb        # Backs Ai::Summarize (purpose "summarize")
└── app_demo/greeting.text.erb   # Backs the demo greeting (purpose "app_demo.greeting")

app/models/
└── ai_call.rb                   # AiCall ledger (per-dispatch telemetry + spend)

app/jobs/concerns/
└── ai_streamable.rb             # Streaming machinery (docs/patterns/ai-streaming.md)

app/services/
├── ai.rb                        # Namespace + error hierarchy (incl. BudgetExceededError)
├── ai/
│   ├── client.rb                # Factory (entry point) + InlinePrompt/PromptEnginePrompt
│   ├── promptable.rb            # Ai::Promptable concern (class-level DSL for prompt POROs)
│   ├── prompt.rb                # Ai::Prompt — strict repo prompt renderer
│   ├── summarize.rb             # Flagship capability (docs/patterns/ai-capability.md)
│   ├── instrumentation.rb       # AiCall ledger + budget wrapper (prepended onto adapters)
│   ├── budget.rb                # Per-account monthly spend guard
│   ├── pricing.rb               # Model list-price table (CUSTOMIZE)
│   ├── response_parser.rb       # JSON extraction
│   └── clients/
│       ├── ruby_llm.rb          # RubyLLM provider (stages prompt cache boundaries)
│       ├── anthropic.rb         # Anthropic SDK provider (legacy)
│       └── open_ai.rb           # OpenAI HTTP provider

config/initializers/ai.rb        # Monthly budget cap (commented example)
spec/evals/                      # LLM eval harness (docs/patterns/llm-evals.md)
```
