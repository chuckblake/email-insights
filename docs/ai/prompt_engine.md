---
title: PromptEngine
description: YAML-based prompt management, RenderedPrompt API, and integration with Ai::Promptable
category: application
applies_to: [ruby, ai, prompt-engine]
last_updated: 2026-03-26
---

# PromptEngine

> **PromptEngine is the OPTIONAL secondary prompt path.** The canonical prompt
> store is `app/prompts/` — repo-versioned ERB rendered via `Ai::Prompt` (see
> `app/prompts/README.md` and `docs/patterns/ai-capability.md`). Reach for
> PromptEngine when business stakeholders need to iterate a prompt at runtime
> without a deploy; default to repo prompts otherwise. The demo greeting shows
> both: its default path renders `app/prompts/app_demo/greeting.text.erb`, and
> an explicit slug routes through PromptEngine (`AppDemo::AiAskJob`).

PromptEngine manages AI prompts in the database. Prompts are authored as YAML files, imported via `rake prompts:import`, stored in PostgreSQL, and rendered at runtime with variable interpolation.

## Pipeline: YAML to Database to Rendering

```
db/data/prompts/*.yml  -->  rake prompts:import  -->  Database  -->  PromptEngine.render(slug, vars)  -->  RenderedPrompt
```

1. **Author YAML** in `db/data/prompts/` with `system_message`, `content`, model config, and `{{variable}}` placeholders.
2. **Import** with `rake prompts:import` (runs automatically in `db/seeds.rb` and `bin/docker-entrypoint`).
3. **Render** at runtime: `PromptEngine.render(slug, { variable: value })` interpolates variables and returns a `RenderedPrompt`.

## YAML Format

Each prompt file has two key text fields plus optional model configuration:

```yaml
---
name: Category Analysis
slug: company-bootstrap-category-analysis
description: Analyze company website content for one metric category.
model: claude-sonnet-4-5
temperature: 0.3
max_tokens: 4000
json_mode: false
status: enabled
system_message: |
  You are a venture capital analyst. Respond with valid JSON...
content: |
  Analyze the following data for the {{category}} category.
  Company: {{company_name}}
```

- **`system_message`** -- the system prompt (LLM instruction). Sent as the system prompt to the model.
- **`content`** -- the user message template. Variables use `{{variable_name}}` interpolation syntax.
- **`model`**, **`temperature`**, **`max_tokens`** -- model configuration (can be overridden by the calling prompt class).

## Method Signatures

```ruby
# Render a prompt (returns RenderedPrompt without executing)
PromptEngine.render(slug, params_hash) -> RenderedPrompt

# Execute a prompt (renders and sends to AI)
PromptEngine.execute(slug, params_hash) -> Hash
```

## RenderedPrompt API

After calling `PromptEngine.render`, you get a `RenderedPrompt` with these methods:

| Method | Returns | Description |
|--------|---------|-------------|
| `.system_message` | String | The rendered system prompt (with variables interpolated) |
| `.content` | String | The rendered user message (with variables interpolated) |
| `.model` | String | Model from the prompt record (e.g. `"claude-sonnet-4-5"`) |
| `.temperature` | Float | Temperature from the prompt record |
| `.max_tokens` | Integer | Max tokens from the prompt record |

## CRITICAL: Always Use Explicit Hash Syntax

`PromptEngine.render(slug, params)` expects `params` as a **positional Hash argument**, not keyword arguments.

```ruby
# WRONG - passes keyword arguments, NOT a hash
rendered = PromptEngine.render("my-prompt",
  param1: value1,
  param2: value2
)
# => ArgumentError: unknown keywords: :param1, :param2

# CORRECT - explicit hash with curly braces
rendered = PromptEngine.render("my-prompt", {
  param1: value1,
  param2: value2
})
```

## PromptEngine + Promptable Integration

The recommended pattern for DB-managed prompts is to create a prompt class with `include Ai::Promptable` and set `prompt_engine_slug`. The concern handles rendering automatically:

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

  # system_prompt -- automatic from PromptEngine (rendered.system_message)
  # content -- automatic from PromptEngine (rendered.content)

  def prompt_engine_variables
    { website_content: @website_content, category: @category }
  end
end

# Usage
prompt = Ai::Prompt::CategoryAnalysis.new(website_content: data, category: "revenue")
result = Ai::Client.from_prompt(prompt).ask
```

**How it works inside Promptable:**

1. `prompt_engine_slug` tells Promptable to call `PromptEngine.render(slug, prompt_engine_variables)`.
2. The `rendered` result is memoized on the instance.
3. `system_prompt` returns `rendered.system_message` (unless overridden).
4. `content` returns `rendered.content` (unless overridden, e.g. for caching).
5. `model` and `temperature` fall back through: PromptEngine > class DSL > defaults.

When you override `content` (e.g. to wrap with `Ai::Client.cached_content`), the system prompt still comes from PromptEngine automatically.

## Direct Usage (without Promptable)

For quick one-off calls without a prompt class:

```ruby
# Via factory method
client = Ai::Client.from_prompt_engine("content-analysis", { profile: data }, provider: :ruby_llm)
result = client.ask

# Manual render + client
rendered = PromptEngine.render("content-analysis", { profile: data })
client = Ai::Client.from_rubyllm(model: rendered.model, system_prompt: rendered.system_message)
result = client.ask(rendered.content)
```

## Correct Usage Patterns

### Pattern 1: Inline Hash (preferred for few params)

```ruby
rendered = PromptEngine.render("content-analysis", {
  user_profile: profile_data,
  reference_name: document.title,
  reference_brief: brief
})
```

### Pattern 2: Variable Hash (preferred for many params)

```ruby
prompt_params = {
  account_name: account.name,
  content: content,
  suggestions: include_suggestions
}

rendered = PromptEngine.render("account-profile-from-raw-text", prompt_params)
```

## Checklist

- [ ] YAML file exists in `db/data/prompts/` with `system_message` and `content`
- [ ] Prompt imported via `rake prompts:import`
- [ ] Parameters wrapped in explicit `{}` hash
- [ ] Parameter names match `{{variable}}` placeholders in the YAML
- [ ] Using `rendered.content` for the user message and `rendered.system_message` for the system prompt
- [ ] For reusable prompts, using Promptable with `prompt_engine_slug` instead of direct `PromptEngine.render`

## Common Errors

| Error | Cause | Fix |
|-------|-------|-----|
| `ArgumentError: unknown keywords: :param1, :param2` | Missing `{}` around params | Add explicit hash braces |
| `ActiveRecord::RecordNotFound` | Prompt slug not in database | Run `rake prompts:import` or create via admin UI |
| `NoMethodError: undefined method 'content'` | Wrong return type assumption | Use `rendered.content` |
