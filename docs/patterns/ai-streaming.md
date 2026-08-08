---
title: "Pattern: AI Streaming"
description: "Streaming LLM responses into the UI over Turbo Streams via the AiStreamable job concern"
category: pattern
status: KERNEL   # shipped with the template — this doc is the recipe for extending it
applies_to: [ai, llm, turbo-streams, background-jobs]
last_updated: 2026-07-19
---

# Pattern: AI Streaming

Stream an LLM response chunk-by-chunk into the page from a background job.
The generic machinery lives in the `AiStreamable` concern
(`app/jobs/concerns/ai_streamable.rb`); `AppDemo::AiStreamJob` is the working
reference implementation.

## When to use / when not to

- Chat-style UIs and any long-form generation where users should see tokens
  as they arrive instead of a spinner.
- NOT for: request/response capabilities (use `docs/patterns/ai-capability.md`
  and `.ask`), or anything without a live UI — streaming buys latency
  perception, nothing else.

## Data model

- A conversation record (the demo uses `Chat`, from `ruby_llm:install`,
  `belongs_to :user, optional: true`) and its messages association. The
  assistant message row is created lazily on the FIRST content chunk and
  finalized with the full response when the stream completes — an aborted
  stream leaves either no row or a partial row that finalization never
  blessed.
- No AiCall row is written by this path (see Gotchas).

## Dependencies

- `AiStreamable` (`app/jobs/concerns/ai_streamable.rb`) — the streaming
  algorithm: typing indicator, lazy message creation, chunk broadcasting,
  finalization, error surface.
- Turbo Streams broadcasting (`Turbo::StreamsChannel`) and a page subscribed
  with `turbo_stream_from` to the job's stream name.
- An LLM chat object exposing `complete { |chunk| ... }` where chunks respond
  to `#content` (`RubyLLM.chat` does).

## Bonding

- **Concern owns the algorithm, job owns the specifics.** The job implements
  seven hooks: `create_assistant_message`, `finalize_assistant_message`,
  `broadcast_ai_typing`, `broadcast_ai_message_inserted`, `broadcast_ai_chunk`,
  `broadcast_ai_message_final`, `broadcast_ai_stream_error`. Unimplemented
  hooks raise `NotImplementedError`.
- **Stream naming** ties job to page: the job broadcasts to
  `"app_demo_ai_chat_#{chat.id}"`; the view subscribes to the same name.
  Scope stream names by the conversation record so users only receive their
  own stream.
- **Job idiom** (`docs/patterns/background-jobs.md`): the job takes ids; the
  message is re-found through the owning chat association.

## Steps

1. **Include the concern in a job** and drive it from `perform`:

   ```ruby
   class MyFeature::StreamJob < ApplicationJob
     include AiStreamable

     def perform(conversation_id, message_id)
       @conversation = Conversation.find(conversation_id)   # or account-scoped re-find
       @conversation.messages.find(message_id)              # re-find through the owner

       stream_ai_completion { build_llm_chat(@conversation) }
     rescue => e
       surface_ai_stream_error(e) if @conversation
       Rails.logger.error "[#{self.class.name}] #{e.class}: #{e.message}"
     end
   end
   ```

   Prefer the block form — it defers chat construction (history replay) until
   after the typing indicator is visible.

2. **Implement the hooks** with your stream name, targets, and partials —
   copy the hook section of `AppDemo::AiStreamJob` and swap the specifics:
   the typing indicator replace, the message-shell append, the raw chunk
   append into `..._content`, and the final `simple_format` update that
   replaces the raw chunks with formatted HTML.

3. **Subscribe the page**: `<%= turbo_stream_from "my_stream_name" %>` plus
   the target elements (`ai-typing-indicator`, messages container, per-message
   content div).

4. **Enqueue on user input** — controller creates the user message, then
   `MyFeature::StreamJob.perform_later(conversation.id, message.id)`.

## Tests

Mirror `spec/jobs/concerns/ai_streamable_spec.rb` and
`spec/jobs/app_demo/ai_stream_job_spec.rb`:

- The concern is tested once with a recording harness (hooks push events) and
  a fake chat whose `complete` yields chunk structs — asserting order: typing
  on → lazy create → insert → typing off → chunks → finalize → typing off.
- Job specs stub `Turbo::StreamsChannel` broadcast methods and `RubyLLM.chat`,
  then assert the persisted assistant message and the error broadcast on
  failure. Don't re-test the streaming algorithm per job.

## Gotchas

- **This path bypasses the AiCall ledger.** `chat.complete` talks to RubyLLM
  directly, not through the `Ai::Clients` adapters, so no AiCall row, no
  budget check. If a streaming feature needs cost tracking, write an AiCall
  row in the job after completion (tokens from the final message when
  available) — or accept the gap deliberately.
- **nil-content chunks are normal** (tool calls, keep-alives) — the concern
  skips them; don't treat them as errors.
- **The message shell is created on the first CONTENT chunk**, not up front —
  an errored stream before any content leaves nothing to clean up.
- **Escape error text.** The error surface interpolates into raw HTML — keep
  the `ERB::Util.html_escape` from the reference implementation.
- **Typing indicator must always come down** — the concern hides it on
  completion and `surface_ai_stream_error` hides it on failure; if you add
  early returns to `perform`, keep the rescue calling the error surface.

## Related patterns

- `docs/patterns/ai-capability.md` — non-streaming capabilities
- `docs/patterns/background-jobs.md` — job idiom the stream job follows
- `docs/background_broadcasting.md` — broadcast helpers and conventions
- `docs/conventions/hotwire/` — Turbo Stream conventions
