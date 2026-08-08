---
title: "Pattern: Background Jobs"
description: "The job idiom: ids not objects, scoped re-finds, idempotency, account-tagged logs, _later/_now naming"
category: pattern
status: KERNEL   # shipped with the template — this doc is the recipe for extending it
applies_to: [background-jobs, solid-queue]
last_updated: 2026-07-19
---

# Pattern: Background Jobs

The bonding-rules idiom every job in this app follows. Reference
implementations: `AppDemo::AiStreamJob` (scoped re-find),
`VerifyPendingPaymentsJob` (idempotency guard), `AppDemo::RedirectJob`
(a documented exemption).

## When to use / when not to

- Anything slower than a request should tolerate: external API calls (AI,
  Stripe), email, fan-out work, scheduled sweeps.
- NOT for: work the response depends on, or transactional steps that must
  fail the request when they fail.

## Data model

Jobs own no tables. They operate on domain records by id and, for multi-stage
pipelines, coordinate through a tracking row on an existing record (see
`docs/conventions/integrations/solid_queue_patterns.md`) — never in-process
state.

## Dependencies

- SolidQueue (`config/queue.yml`, cron in `config/recurring.yml`), Mission
  Control at `/jobs`.
- `retry_on`/`discard_on` policies per
  `docs/conventions/integrations/solid_queue_patterns.md`.

## Bonding

The four rules that bind jobs to the rest of the system:

1. **Jobs take ids, not objects.** Serialized records go stale between
   enqueue and perform (GlobalID deserialization also raises on deleted
   records before your code runs). Pass `record.id`; pass owner ids when the
   scope needs them.

2. **Re-find within the appropriate scope.** The re-find is where tenant
   isolation is enforced — find child records through their owning
   association so a forged/stale id raises `ActiveRecord::RecordNotFound`
   instead of touching another tenant's data:

   ```ruby
   def perform(account_id, document_id)
     account = Account.find(account_id)
     document = account.documents.find(document_id)  # scoped re-find
   end
   ```

   The "appropriate scope" is the record's ownership root. When a record HAS
   no owner, the class itself is the root — say so in a comment.
   `AppDemo::AiStreamJob` shows both halves: `Chat` is ownerless-by-design
   (`belongs_to :user, optional: true` — anonymous demo chats), so
   `Chat.find` is the root find, and the message is re-found through
   `chat.messages.find`. A job argument that is not a record reference at all
   (e.g. `AppDemo::RedirectJob`'s URL) is a documented exemption — the job
   carries an inline comment stating why and what callers owe instead.

3. **Idempotent.** SolidQueue retries, cron overlaps, and webhooks race
   sweeps — every job must be safe to run twice. Techniques, cheapest first:
   - **State-scope query** — sweep only records still in the target state
     (`Payment.pending.where("created_at < ?", 1.hour.ago)`).
   - **Re-check under a row lock** — for the race between the query and the
     mutation: `record.with_lock { next-state work only if record.pending? }`
     (`VerifyPendingPaymentsJob#activate_payment` — prevents double
     subscription extension and double email).
   - **Dedup at enqueue** — `limits_concurrency to: 1, key: ->(id, *) { "thing_#{id}" }`.
   If a job is idempotent for a non-obvious reason, prove it in a comment
   instead of adding a redundant guard.

4. **Tag logs with account context.** `Current` attributes are request-scoped
   — they are EMPTY inside a job, so the error-context middleware
   (`config/initializers/error_context.rb`) has nothing to attach. Put the
   tenant in the log line yourself, in the `[JobClass]`-prefixed format:

   ```ruby
   Rails.logger.info "[MyFeature::EnrichJob] account=#{account.id} document=#{document.id} enriched"
   ```

   For AI work, attribution goes one further: pass `account:`/`user:` into
   `Ai::Client` factories so the AiCall ledger row carries the tenant
   (`docs/patterns/ai-capability.md`).

## Naming: `_later` / `_now`

Domain code shouldn't know job class names. Give the model (or service) an
intention-revealing method pair — `_later` enqueues, `_now` does the work —
and keep the job a thin shell that calls the `_now` method:

```ruby
class Document < ApplicationRecord
  def enrich_later = MyFeature::EnrichJob.perform_later(account_id, id)

  def enrich_now
    # the actual work — callable synchronously from console/tests
  end
end

class MyFeature::EnrichJob < ApplicationJob
  def perform(account_id, document_id)
    account = Account.find(account_id)
    account.documents.find(document_id).enrich_now
  end
end
```

Callers read as intent (`document.enrich_later`), the sync path stays
console-testable, and the job stays boilerplate.

## Steps

1. Name the work as a `_later`/`_now` pair on the owning model or service.
2. Create the job: ids-only `perform`, scoped re-finds first, then delegate.
3. Choose retry/discard policy per the SolidQueue conventions doc; put the
   catch-all `discard_on StandardError` last.
4. Make it idempotent (state scope, lock re-check, or concurrency key) — or
   comment the proof.
5. Add account-tagged log lines at the meaningful transitions.
6. Cron jobs: register in `config/recurring.yml`, never in code.

## Tests

Per `docs/conventions/testing/rspec/job_specs.md`:

- Logic via `perform_now`; queueing in a separate `describe "queuing"` block
  with `have_enqueued_job`.
- One example proving the scoped re-find raises for a foreign id.
- One example proving idempotency: run twice, assert no double effect
  (`spec/jobs/verify_pending_payments_job_spec.rb` "idempotency" context —
  including the mid-flight race via the lock guard).
- Assert `_later` methods enqueue with ids, not records.

## Gotchas

- **`discard_on ActiveRecord::RecordNotFound` vs. crash** — deleted-before-
  perform is normal in sweeps; decide explicitly instead of letting it retry
  five times.
- **`Current` doesn't travel.** Anything you need from the request (user,
  account, request id) must be passed as an argument — as an id.
- **Locks guard rows, not mailers.** Keep the `deliver_later` INSIDE the
  locked/guarded branch or a retry re-sends it (see
  `VerifyPendingPaymentsJob`).
- **Overlapping cron** — a slow hourly sweep can overlap its next tick; the
  state-scope query is what makes that safe, not the schedule.
- **Don't pass records "just this once."** GlobalID makes it look free until
  the first stale-record exception at 3am.

## Related patterns

- `docs/conventions/integrations/solid_queue_patterns.md` — retries, concurrency, pipelines
- `docs/jobs.md` — queue topology and job inventory
- `docs/patterns/ai-capability.md` / `docs/patterns/ai-streaming.md` — AI work in jobs
- `docs/conventions/testing/rspec/job_specs.md` — job spec conventions
