# SolidQueue Patterns

Queue configuration lives in `config/queue.yml`. Recurring (cron) jobs live in `config/recurring.yml`. The dashboard is Mission Control — Jobs, mounted at `/jobs` behind `AdminConstraint`.

## Use `discard_on` for permanent failures, `retry_on` for transient errors

These are Active Job APIs — they work the same with any adapter. Put the catch-all `discard_on StandardError` last so specific rescues match first.

| Error type | Strategy | Example |
|-----------|----------|---------|
| Network timeout | `retry_on` with backoff | `Net::ReadTimeout`, `Faraday::ConnectionFailed` |
| Rate limit | `retry_on` with backoff | `Ai::RateLimitError` |
| Bad input / validation | `discard_on` with status update | `ValidationError` |
| Missing data | `discard_on` with logging | `ActiveRecord::RecordNotFound` |
| Unknown / unexpected | `discard_on StandardError` (catch-all) | Last in chain |

```ruby
# GOOD: combined error handling
class ExternalApiJob < ApplicationJob
  retry_on Net::ReadTimeout, wait: :polynomially_longer, attempts: 5
  retry_on Faraday::ConnectionFailed, wait: 30.seconds, attempts: 3

  discard_on ValidationError do |job, error|
    record = Record.find_by(id: job.arguments.first)
    record&.update!(status: :failed, data: { error: error.message })
  end

  discard_on StandardError do |job, error|
    Rails.logger.error "[#{job.class.name}] failed: #{error.message}"
    Rails.logger.error error.backtrace.join("\n")
  end
end
```

## Use `limits_concurrency` to throttle API calls and prevent duplicates

SolidQueue ships concurrency controls on `ApplicationJob`. Declare a `key` (a lambda over job arguments or a static string) and a `to:` limit. Optionally set a `duration:` lease window — jobs that exceed it are considered stale and freed.

| Limit | Controls | Use case |
|-------|----------|----------|
| `to: N` | Max concurrent running jobs with the same key | API rate limits |
| `to: 1` + lambda key per resource | Prevent duplicates for the same record | Deduplication |

```ruby
# GOOD: global API rate limiting across all AI jobs
class AiAnalysisJob < ApplicationJob
  limits_concurrency to: 10, key: "ai_api_calls", duration: 10.minutes
end
```

```ruby
# GOOD: prevent concurrent processing for the same resource
class DocumentAnalysisJob < ApplicationJob
  limits_concurrency to: 1,
                     key: ->(document, *) { "doc_#{document.id}" },
                     duration: 30.minutes
end
```

| Key pattern | Scope |
|-------------|-------|
| `"ai_api_calls"` | Global across all AI jobs |
| `->(host, *) { "sync_#{host}" }` | Per-domain rate limiting |
| `->(user, *) { "user_#{user.id}" }` | Per-user job limits |
| `->(doc, *) { "doc_#{doc.id}" }` | Per-resource dedup |

Jobs blocked by `limits_concurrency` move into the `blocked` state and are released automatically when a slot opens (or when `duration` expires). No retry wiring is needed.

## Multi-stage pipelines: coordinate with a tracking row

SolidQueue does not ship a batches API. For fan-out/fan-in work, use a small tracking row (or a JSONB column on an existing record) and let the last child job enqueue the finalizer.

```ruby
# GOOD: parent spawns children, last one home enqueues FinishJob
class OrchestratorJob < ApplicationJob
  def perform(resource_id)
    resource = Resource.find(resource_id)
    items = WorkItem.all

    resource.update!(
      pipeline_total: items.count,
      pipeline_completed: 0,
      pipeline_started_at: Time.current
    )

    items.each { |item| WorkerJob.perform_later(resource.id, item.id) }
  end
end

class WorkerJob < ApplicationJob
  def perform(resource_id, item_id)
    # ...do the work...

    resource = Resource.lock.find(resource_id)
    resource.increment!(:pipeline_completed)

    if resource.pipeline_completed >= resource.pipeline_total
      FinishJob.perform_later(resource.id)
    end
  end
end
```

If you need true batches (shared state, failure handling across siblings), reach for a gem like `active_job-batches` rather than reinventing it.

## Use `config/recurring.yml` for cron, not in-code schedules

```yaml
# config/recurring.yml
production:
  verify_pending_payments:
    class: VerifyPendingPaymentsJob
    schedule: "0 * * * *"
  database_backup:
    class: DatabaseBackupJob
    schedule: "0 */6 * * *"
```

Only the environment block that matches `Rails.env` runs, so staging/production isolation is implicit. Pass arguments with `args: [...]` and a target queue with `queue: "critical"` if needed.

## Isolate job queues across shared-database environments

### The problem

PR preview branches (or staging variants) that share a database also share the `solid_queue_*` tables. Without isolation, workers from different deployments compete for the same jobs:

- The wrong container processes a job meant for another branch
- `NameError: uninitialized constant SomeNewJob` when a branch introduces a new job class but another branch's worker picks it up
- Turbo Stream broadcasts go to the wrong container's Action Cable, so users see nothing

### Solution: Active Job `queue_name_prefix`

Unlike GoodJob's worker-side queue-string prefix, SolidQueue uses Active Job's built-in `queue_name_prefix` — applied at enqueue time.

```ruby
# config/environments/staging.rb
config.active_job.queue_name_prefix = "staging"
config.active_job.queue_name_delimiter = "_"
```

The template already wires this up in `config/initializers/solid_queue.rb` for staging. For per-branch isolation, extend it with an env var:

```ruby
# config/initializers/solid_queue.rb
Rails.application.configure do
  prefix = ENV["QUEUE_PREFIX"] || (Rails.env.staging? ? "staging" : nil)
  if prefix
    config.active_job.queue_name_prefix = prefix
    config.active_job.queue_name_delimiter = "_"
  end
end
```

Then set `QUEUE_PREFIX=pr-142` on the preview deployment. A job that normally runs on `default` will be enqueued on `pr-142_default` and only a worker configured for `pr-142_default` will pick it up.

Update `config/queue.yml` on the preview to include the prefixed queues, or configure the worker to subscribe to every prefixed variant explicitly.

### Alternative: inline execution on preview branches

If preview branches do not need async behavior, switch the adapter:

```ruby
# config/environments/preview.rb
config.active_job.queue_adapter = :inline
```

Jobs run synchronously in the request cycle. Simpler, but you lose Turbo Stream broadcasts that depend on separate worker processes.

---

## Checklist

- [ ] Permanent failures use `discard_on` with status updates and logging
- [ ] Transient failures use `retry_on` with backoff
- [ ] `discard_on StandardError` is the last catch-all in the chain
- [ ] API-bound jobs use `limits_concurrency to: N, key: ...`
- [ ] Deduplication uses `limits_concurrency to: 1` with a resource-specific lambda key
- [ ] Multi-stage pipelines coordinate via a tracking row, not an in-process batch API
- [ ] Cron schedules live in `config/recurring.yml`, not in the initializer
- [ ] Shared-database environments set `active_job.queue_name_prefix` for isolation
