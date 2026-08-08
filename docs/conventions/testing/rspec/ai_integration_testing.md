---
title: AI Integration Testing
description: VCR and WebMock patterns for testing AI/LLM features with recorded API responses
category: convention
applies_to: [rspec, testing, ai, llm, vcr, webmock, integration]
last_updated: 2026-04-01
---

# AI Integration Testing

## When to use

Use VCR-cassette-backed integration tests for any feature that calls an external AI/LLM API. These tests send real prompts to real models, record the response once, then replay instantly on every subsequent run. This proves your prompts and data produce correct results -- not just that your parsing code works with canned stubs.

## VCR + WebMock setup

```ruby
# spec/support/vcr.rb
require "vcr"
require "webmock/rspec"

VCR.configure do |config|
  config.cassette_library_dir = "spec/cassettes"
  config.hook_into :webmock                              # NOT :faraday
  config.allow_http_connections_when_no_cassette = false  # CRITICAL
  config.default_cassette_options = { record: :once }

  # Filter sensitive data from cassettes
  config.filter_sensitive_data("<ANTHROPIC_API_KEY>") { ENV["ANTHROPIC_API_KEY"] }
  config.filter_sensitive_data("<OPENAI_API_KEY>") { ENV["OPENAI_API_KEY"] }

  # Also filter keys from Rails credentials
  config.filter_sensitive_data("<ANTHROPIC_API_KEY>") do
    Rails.application.credentials.dig(:llm, :anthropic)
  end
end
```

**Why `:webmock` not `:faraday`:** Many specs use `WebMock.stub_request` for non-AI HTTP calls (payment webhooks, URL validators, external APIs). When VCR hooks into `:webmock`, they share the same interception layer and coexist. With `:faraday`, WebMock is not loaded and those specs break.

**Why `allow_http_connections_when_no_cassette = false`:** With the `:webmock` hook, VCR controls all HTTP. If set to `true`, every spec without a cassette hits the real network -- system specs hang, background jobs make real API calls, the full suite takes forever.

## Cassette organization

```
spec/cassettes/
  ai/
    content_analysis/
      summary.yml
      sentiment.yml
      key_topics.yml
    document_processing/
      extraction.yml
      classification.yml
  stripe/
    checkout_session.yml
```

Name cassettes by feature and scenario, not by model or class name. This makes it obvious what is being tested when browsing the cassette directory.

## One `it` block per cassette

RSpec `let` is memoized **per example**, not per context. Every `it` block triggers a fresh `let(:result)` evaluation, which means a fresh API call (or cassette replay). Multiple `it` blocks in the same context multiply your API calls during recording.

```ruby
# WRONG -- 4 it blocks = 4 API calls during recording
context "content analysis" do
  let(:result) { Ai::ContentAnalyzer.new(document).analyze }

  it "extracts the summary" do
    expect(result[:summary]).to be_present
  end

  it "identifies the sentiment" do
    expect(result[:sentiment]).to eq("positive")
  end

  it "scores confidence" do
    expect(result[:confidence]).to be_between(0.8, 1.0)
  end

  it_behaves_like "valid ai response"  # creates MORE it blocks
end

# RIGHT -- 1 it block = 1 API call, 1 cassette
context "content analysis" do
  it "extracts summary, sentiment, and confidence with correct values" do
    result = Ai::ContentAnalyzer.new(document).analyze

    expect(result[:summary]).to be_present
    expect(result[:sentiment]).to eq("positive")
    expect(result[:confidence]).to be_between(0.8, 1.0)
    expect(result).to include(
      summary: a_kind_of(String),
      sentiment: a_kind_of(String),
      confidence: a_kind_of(Float)
    )
  end
end
```

This also applies to `shared_examples` -- they create separate `it` blocks. Inline all assertions instead.

## Loading prompts from YAML

If you use PromptEngine, load prompts from the YAML source files rather than creating fixture stubs. Fixture stubs drift from real prompts and produce wrong AI responses.

```ruby
# spec/support/prompt_loader.rb
module PromptLoader
  def load_prompts_from_yaml!(slug)
    path = Rails.root.join("db/data/prompts/#{slug}.yml")
    data = YAML.safe_load_file(path)

    prompt = PromptEngine::Prompt.find_or_create_by!(slug: slug) do |p|
      p.name = data["name"]
      p.content = data["content"]
    end

    # Skip if content unchanged
    prompt.update!(content: data["content"]) unless prompt.content == data["content"]
    prompt
  end
end
```

**Transaction caveat:** `before(:all)` runs outside transactions, which can cause FK violations. Use `before` (per-example) instead -- the skip-if-unchanged check makes it fast after the first example.

## Assertion patterns

### Semantic accuracy -- flexible string matching

AI output varies in phrasing. Match on semantic content, not exact strings:

```ruby
# Flexible: accepts any phrasing that captures the concept
expect(result["summary"].downcase).to satisfy("mention revenue AND growth") { |v|
  (v.include?("revenue") || v.include?("earnings")) &&
  (v.include?("growth") || v.include?("increase"))
}
```

### Anti-hallucination -- verify null for missing data

If the input does not contain certain information, the AI should not invent it:

```ruby
# Document has no author listed -- should not hallucinate one
expect(result["author"]).to be_nil
```

### Score ranges derived from rubrics

If your prompts include scoring rubrics, derive expected ranges from the rubric and the test data. Do not use arbitrary ranges.

```ruby
# Rubric: name worth 50%, description worth 50%
# Test document has clear name but vague description
expect(result["score"]).to be_between(60, 85)
```

Typical patterns from real data:
- **Rich data sections:** AI scores 80-100 consistently
- **Sparse data:** AI scores 40-75, wider ranges needed
- **Inferred data (not explicitly stated):** Highly variable, use wide ranges (30-95)

### Structural checks

Verify the response has the expected shape regardless of content:

```ruby
expect(result).to include(
  "extracted_data" => a_kind_of(Hash),
  "confidence_score" => a_kind_of(Numeric),
  "reasoning" => a_kind_of(String)
)
```

## Tagging with `:ai_integration`

Tag all AI integration specs so they can be run or excluded selectively:

```ruby
# spec/ai/content_analysis/summary_spec.rb
RSpec.describe "Content analysis - summary", :ai_integration do
  # ...
end
```

```ruby
# spec/support/ai_integration_helpers.rb
RSpec.configure do |config|
  config.include AiIntegrationHelpers, :ai_integration
end
```

Run just AI tests: `rspec --tag ai_integration`

Exclude from CI if needed: `rspec --tag ~ai_integration`

## Workflow

### Normal development

```bash
rake spec  # AI cassettes replay in < 1 second, no API calls
```

### Re-record after prompt changes

```bash
# Delete the cassette for the changed prompt
rm spec/cassettes/ai/content_analysis/summary.yml

# Run specs -- VCR records the missing cassette
rspec spec/ai/content_analysis/summary_spec.rb
```

### Re-record everything

```bash
rm -rf spec/cassettes/ai/
VCR_RECORD=all rspec spec/ai/
```

Re-recording makes real API calls, so it is slower (seconds per call) and costs money. Only re-record when prompts or input data change.

## Common pitfalls

| Pitfall | Symptom | Fix |
|---------|---------|-----|
| `hook_into :faraday` without WebMock | `stub_request` undefined in other specs | Use `hook_into :webmock` |
| `allow_http_connections_when_no_cassette = true` | Full suite hangs, takes 10+ minutes | Set to `false` |
| `let(:result)` with multiple `it` blocks | N API calls instead of 1 per cassette | One `it` block per context |
| `shared_examples` / `it_behaves_like` | Creates extra `it` blocks = extra API calls | Inline all assertions |
| `before(:all)` for prompt loading | FK violation on prompt version tables | Use `before` (per-example) with skip check |
| Prompt fixtures as YAML stubs | Drift from real prompts, wrong AI responses | Load from YAML source files |
| API key in credentials not ENV | Key leaked into cassette | Filter both ENV and `credentials.dig` values |
