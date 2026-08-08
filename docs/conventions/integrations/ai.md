# AI / LLM Integration
## Never call RubyLLM, Anthropic, or OpenAI gems directly — always use `Ai::Client`

The client layer provides unified error handling, logging, and credential management.

```ruby
# GOOD
Ai::Client.ask("Classify this text")

# BAD: bypasses error handling, logging, credential management
chat = RubyLLM.chat(model: "claude-haiku-4-5")
chat.ask("Classify this text")
```

## Every AI interaction should have a prompt class

For anything beyond a throwaway one-liner, define a prompt class with `include Ai::Promptable`. This gives you a single place for model config, system prompt, content, and tools -- making prompts testable, reusable, and easy to find.

## Choose the right provider factory

| Need | Factory | Example |
|------|---------|---------|
| General AI / quick one-off | `Ai::Client.ask(prompt)` | Classification, extraction |
| Reusable prompt class | `Ai::Client.from_prompt(prompt)` | Any prompt with `include Ai::Promptable` |
| Chat with memory | `Ai::Client.from_rubyllm(user:)` | Conversational flows |
| Tools / function calling | `Ai::Client.from_rubyllm(tools:)` | Agent-style workflows |
| PDF / document analysis | `Ai::Client.from_rubyllm` with `with:` | Document parsing |
| Cached content (parallel prompts) | `Ai::Client.cached_content` | Multiple prompts against same source |
| OpenAI-specific models | `Ai::Client.from_openai` | GPT-4, DALL-E |
| PromptEngine prompts | `Ai::Client.from_prompt_engine` | DB-managed prompts |

Default to RubyLLM for everything. The Anthropic SDK client exists for edge cases but RubyLLM handles Anthropic models, PDFs, and caching natively.

## Choose prompt strategy by reuse scope AND iteration speed

Two dimensions determine where a prompt should live:

1. **Technical reuse** — how many call sites use it
2. **Business iteration** — how often the prompt content changes relative to the code, and who changes it

| Scope | Strategy | When |
|-------|----------|------|
| One-off, stable instruction | Inline prompt string | Simple extraction, formatting, technical instructions that rarely change |
| Reusable across jobs/services | PORO with `include Ai::Promptable` | Default for all reusable prompts, content is stable |
| Business criteria or iterable content | Promptable + `prompt_engine_slug` | Scoring rubrics, classification categories, domain descriptions, A/B testing, runtime editing |
| Cached content (parallel) | Promptable + `cache_content true` | N prompts against the same source |

**The key question is: what changes faster — the code or the prompt content?** If the prompt encodes business rules that stakeholders will want to tune without deploying, use PromptEngine even if it has a single call site.

### Prompt storage smells — signs you picked the wrong strategy

| Smell | Likely fix |
|-------|-----------|
| Inline prompt contains scoring rubrics, thresholds, or category lists | Move to PromptEngine — business criteria will be iterated |
| Inline prompt describes the business domain or product positioning | Move to PromptEngine — positioning changes at product speed, not code speed |
| Non-engineers ask for prompt changes that require a deploy | Move to PromptEngine |
| PromptEngine prompt hasn't changed in 6+ months and has one call site | Consider inlining — the overhead isn't earning its keep |
| Promptable class is copy-pasted with minor variations | Consider PromptEngine with variables instead |

```ruby
# Inline: simple one-off
Ai::Client.from_rubyllm(system_prompt: "You extract keywords", temperature: 0.3).ask(text)

# Prompt class: reusable (the standard pattern)
prompt = MyFeature::KeywordExtractor.new(text: user_text)
Ai::Client.from_prompt(prompt).ask
```

## Define prompt classes with `Ai::Promptable`

`Ai::Promptable` is an ActiveSupport::Concern that provides a class-level DSL for static config and instance methods for dynamic content. Every prompt class is a plain Ruby object (PORO) -- no inheritance required.

### Class-level DSL

| DSL method | Default | Purpose |
|------------|---------|---------|
| `model` | `"claude-haiku-4-5"` | LLM model identifier |
| `temperature` | `nil` (provider default) | Sampling temperature |
| `provider` | `:ruby_llm` | Which Ai::Client provider to use |
| `prompt_engine_slug` | `nil` | PromptEngine slug for DB-managed prompts |
| `cache_content` | `false` | Enable prompt caching pattern |

### Instance methods to override

| Method | Default behavior | Override when |
|--------|-----------------|---------------|
| `system_prompt` | From PromptEngine if slug set, else raises | You need a hardcoded system prompt |
| `content` | From PromptEngine if slug set, else raises | You need custom user content |
| `tools` | `[]` | You need function calling |
| `prompt_engine_variables` | `{}` | You need to pass variables to PromptEngine |

### Without PromptEngine -- override `system_prompt` and `content` directly

```ruby
class Ai::Prompt::SimpleSummarizer
  include Ai::Promptable

  model "claude-haiku-4-5"
  temperature 0.3

  def initialize(text:)
    @text = text
  end

  def system_prompt = "You are a concise summarizer."
  def content = @text
end

# Usage
prompt = Ai::Prompt::SimpleSummarizer.new(text: long_text)
result = Ai::Client.from_prompt(prompt).ask
```

### With PromptEngine -- `system_prompt` and `content` come from the database automatically

```ruby
class Ai::Prompt::CategoryAnalysis
  include Ai::Promptable

  model "claude-sonnet-4-5"
  temperature 0.3
  prompt_engine_slug "company-bootstrap-category-analysis"

  def initialize(website_content:, category:)
    @website_content = website_content
    @category = category
  end

  # system_prompt — automatic from PromptEngine via prompt_engine_slug
  # content — automatic from PromptEngine via prompt_engine_slug

  def prompt_engine_variables
    { website_content: @website_content, category: @category }
  end
end
```

### With prompt caching -- override `content` to use `Ai::Client.cached_content`

```ruby
class Ai::Prompt::CachedAnalysis
  include Ai::Promptable

  model "claude-sonnet-4-5"
  prompt_engine_slug "category-analysis"
  cache_content true

  def initialize(large_text:, question:)
    @large_text = large_text
    @question = question
  end

  # system_prompt — automatic from PromptEngine
  # content — override to handle caching structure
  def content
    Ai::Client.cached_content(@large_text, prompt: @question)
  end
end
```

### Multi-turn chat -- set `user` or `chat` via attr_accessors

```ruby
prompt = MyPrompt.new(text: input)
prompt.user = current_user    # creates a new persisted chat
# OR
prompt.chat = existing_chat   # resumes an existing chat

client = Ai::Client.from_prompt(prompt)
chat = client.new_chat
chat.ask("First question")
chat.ask("Follow-up")
```

### Precedence: PromptEngine > class DSL > defaults

When a prompt has `prompt_engine_slug` set, the PromptEngine values take priority:
- `model`: PromptEngine `rendered.model` > class-level `model` > `"claude-haiku-4-5"`
- `temperature`: PromptEngine `rendered.temperature` > class-level `temperature`
- `system_prompt`: PromptEngine `rendered.system_message` (unless overridden)
- `content`: PromptEngine `rendered.content` (unless overridden)

## Use `claude-haiku-4-5` as the default model -- override explicitly for complex reasoning

```ruby
# Default — fast, cheap, good for extraction/classification
Ai::Client.ask("Classify this: #{text}")

# Override when you need more capability
client = Ai::Client.from_rubyllm(model: "claude-sonnet-4-5")
```

## Let AI errors propagate -- handle at the job or controller boundary

Never rescue `Ai::Error` subtypes in service methods unless you have a concrete retry or fallback strategy.

```ruby
# GOOD: handle errors at the job boundary
class AnalysisJob < ApplicationJob
  retry_on Ai::RateLimitError, wait: :polynomially_longer, attempts: 3
  retry_on Ai::TimeoutError, wait: 5.seconds, attempts: 2
  discard_on Ai::AuthenticationError  # broken creds won't fix themselves

  def perform(text)
    Ai::Client.ask(text)
  end
end
```

```ruby
# BAD: swallowing errors in service methods
def analyze(text)
  Ai::Client.ask(text)
rescue Ai::Error
  nil  # silent failure, caller has no idea it failed
end
```

## Use `Ai::ResponseParser` for structured JSON output -- never raw `JSON.parse`

The parser handles markdown-wrapped JSON, embedded objects, and truncated responses.

```ruby
# GOOD
raw = Ai::Client.ask("Return JSON with keys: summary, score")
parsed = Ai::ResponseParser.new(required_keys: [:summary, :score]).parse(raw)

# BAD: fails on markdown-wrapped JSON ("```json\n{...}\n```")
result = JSON.parse(Ai::Client.ask("Return JSON"))
```

## Mock at the `Ai::Client` level in tests, not at the provider gem level

```ruby
# GOOD: mock from_prompt (standard for prompt classes)
prompt = MyFeature::Summarizer.new(text: "some text")
client = instance_double(Ai::Clients::RubyLLM)
allow(client).to receive(:ask).and_return("mocked response")
allow(Ai::Client).to receive(:from_prompt).with(prompt).and_return(client)

# GOOD: mock the simple ask interface
allow(Ai::Client).to receive(:ask).and_return("mocked response")

# GOOD: mock a specific provider factory
client = instance_double(Ai::Clients::RubyLLM)
allow(client).to receive(:ask).and_return("mocked response")
allow(Ai::Client).to receive(:from_rubyllm).and_return(client)

# BAD: mocking RubyLLM internals — breaks if gem changes
allow(RubyLLM).to receive(:chat).and_return(double(ask: "mocked"))
```

Use VCR cassettes for integration tests with real API calls.

## Use `Ai::Client.cached_content` when running multiple prompts against the same source

Anthropic prompt caching saves ~90% on repeated input tokens. Use it when the same large content (PDF, website text, document) is analyzed by multiple prompts.

```ruby
# GOOD: cached content — first call writes cache (1.25x), subsequent calls read (0.1x)
content = Ai::Client.cached_content(large_text, prompt: "Analyze for revenue metrics")
Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(content)

# GOOD: cached PDF URL
content = Ai::Client.cached_content(url: pdf_url, prompt: "Extract KPIs")
Ai::Client.from_rubyllm(model: "claude-sonnet-4-5").ask(content)
```

```ruby
# BAD: sending the same large content 8 times without caching
categories.each do |cat|
  Ai::Client.from_rubyllm(model: "claude-sonnet-4-5", system_prompt: large_text).ask("Analyze #{cat}")
end
```

**When to use:** Parallel extraction jobs (8 category prompts against the same website), multi-section document analysis (5 prompts against the same PDF), any pattern where N prompts share the same source content.

**How it works:** `cached_content` constructs a `RubyLLM::Content::Raw` with `cache_control: { type: "ephemeral" }` on the large content block. The Anthropic API caches this prefix for 5 minutes. All calls sharing the same prefix get cache hits.

## Do not add custom AI logging -- the client logs automatically

The client logs request/response metadata. Only add logging for business-specific context.

```ruby
# Already logged by the client:
# [Ai::Clients::RubyLLM] model=claude-haiku-4-5 prompt_length=234

# Add only business context:
Rails.logger.info "[ContentAnalysis] analyzing document=#{doc.id}"
result = client.ask(content)
```

---

## Checklist

- [ ] All AI calls go through `Ai::Client`, never direct gem calls
- [ ] Every reusable AI interaction has a prompt class with `include Ai::Promptable`
- [ ] Default model is `claude-haiku-4-5`, overridden explicitly when needed
- [ ] Provider chosen from the factory table based on the specific need
- [ ] AI errors handled at job/controller boundary with `retry_on`/`discard_on`
- [ ] `Ai::ResponseParser` used for structured JSON output
- [ ] Prompt strategy matches both reuse scope AND iteration speed (inline / Promptable / PromptEngine)
- [ ] Prompts with business criteria (scoring rubrics, categories, domain descriptions) use PromptEngine, not inline
- [ ] `Ai::Client.cached_content` used when multiple prompts share the same source content
- [ ] Tests mock at `Ai::Client` level (especially `from_prompt`), not provider gem level
- [ ] No custom logging duplicating what the client already logs
