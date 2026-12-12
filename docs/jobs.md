---
title: Job Queue Architecture
description: SolidQueue configuration, job inventory, and error handling patterns
category: application
applies_to: [rails, background-jobs, solid-queue, infrastructure]
last_updated: 2026-12-12
---

# Job Queue Architecture

Background jobs use SolidQueue with PostgreSQL as the queue backend. Workers and dispatchers run in a separate process started by `bin/dev` (via Procfile) or directly with `bin/jobs`.

The [Render shared deployment](email-insights/render.md) runs the scheduler and one worker inside Puma. It selects `config/queue_render.yml` and limits concurrent browser jobs to one. The separate worker settings below describe the default deployment.

## Queue Configuration

Worker and dispatcher topology live in `config/queue.yml`. Recurring jobs live in `config/recurring.yml`. No code-level queue configuration is needed for the common case.

| Queue | Threads | Purpose |
|-------|---------|---------|
| `critical` | 6 | Payments, urgent system tasks |
| `default` | 5 | General-purpose jobs |
| `admin` | 5 | Admin-triggered operations |
| `low_priority` | 2 | Nightly tasks, cleanup |

Default production splits workers across three processes so `critical` stays responsive even when `low_priority` is saturated. Development uses a single worker that subscribes to `*` — every queue.

Staging isolates jobs from production (when the two share a database) by setting `config.active_job.queue_name_prefix = "staging"` in `config/initializers/solid_queue.rb`. See `docs/conventions/integrations/solid_queue_patterns.md` for per-PR-branch isolation.

## Execution Mode

- **Dedicated workers in production/staging** workers run in dedicated processes (Kamal deploys a `job` role; Procfile runs `bin/jobs`)
- **Development:** `bin/dev` boots a `jobs:` entry that runs `bin/jobs` alongside the web server
- **Test:** `config.active_job.queue_adapter = :test` by default — jobs are enqueued to a test queue and asserted with `assert_enqueued_with` or `perform_enqueued_jobs`

Unlike GoodJob, SolidQueue uses polling rather than Postgres `LISTEN/NOTIFY`. The default 0.1s worker poll interval means jobs pick up within ~100ms in development; tune in `config/queue.yml` if you need faster.

## Cron Jobs

Defined in `config/recurring.yml`. Only the environment block that matches `Rails.env` is scheduled, so development/test do not fire cron entries unless you add them there.

```yaml
production:
  verify_pending_payments:
    class: VerifyPendingPaymentsJob
    schedule: "0 * * * *"
```

Schedule accepts cron expressions (`"0 */6 * * *"`) or fuzzy phrases (`"every 6 hours"`, `"every day at 4am"`).

Two maintenance entries ship enabled under `production` so operational tables don't grow forever:

| Entry | Schedule | What it does |
|-------|----------|--------------|
| `clear_solid_queue_finished_jobs` | every hour at minute 12 | `SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)` — prunes finished job rows |
| `prune_stale_sessions` | every day at 04:17 | Deletes `Session` records inactive for 90+ days (`updated_at` is touched at most hourly on session resume, so this is an inactivity window, not an absolute cap) |

Application-level examples ship commented out below them — uncomment as needed.

## Job Inventory

### Application Jobs

| Job | Queue | Purpose |
|-----|-------|---------|
| `VerifyPendingPaymentsJob` | `default` | Hourly sweep for payments stuck in pending state (webhook failures, expired sessions). Verifies via Stripe API, activates or cleans up. |

### App Demo Jobs

These exist as working examples of job patterns. They ship with `--app-demo` and demonstrate background processing with Turbo Stream broadcasting.

| Job | Purpose | Pattern Demonstrated |
|-----|---------|---------------------|
| `AppDemo::AiAskJob` | Simple AI prompt via `Ai::Client.ask` | One-shot job with broadcast |
| `AppDemo::AiStreamJob` | Streaming chat via `RubyLLM.chat` | Streaming with chunk broadcasting |
| `AppDemo::DelayedNotificationJob` | Send notification after delay | Turbo Stream flash broadcast |
| `AppDemo::EmbeddingJob` | Generate vector embeddings | AI + database persistence |
| `AppDemo::RedirectJob` | Broadcast redirect after delay | Turbo Stream redirect action |
| `AppDemo::SlowTaskJob` | Simulate long-running work | Progress broadcasting pattern |

## Error Handling Patterns

See `docs/conventions/integrations/solid_queue_patterns.md` for the full convention. Summary:

```ruby
class MyJob < ApplicationJob
  # Transient errors — retry with backoff
  retry_on Net::ReadTimeout, wait: :polynomially_longer, attempts: 5
  # AI_SYSTEM_JOBS
  retry_on Ai::RateLimitError, wait: :polynomially_longer, attempts: 3

  # Permanent errors — discard with logging
  discard_on Ai::AuthenticationError
  # /AI_SYSTEM_JOBS
  discard_on StandardError do |job, error|
    Rails.logger.error "[#{job.class.name}] failed: #{error.message}"
  end
end
```

## Monitoring

The Mission Control — Jobs dashboard is mounted at `/jobs` (admin-only, behind `AdminConstraint`). It shows ready, in-progress, scheduled, recurring, and failed jobs per queue, with retry/discard actions.

```ruby
# Console: check queue health
SolidQueue::ReadyExecution.group(:queue_name).count
SolidQueue::ClaimedExecution.joins(:job).group("solid_queue_jobs.queue_name").count
SolidQueue::FailedExecution.count
```

The `bin/rake solid_queue:status` task prints a summary across all queues.

## Files

```
config/queue.yml                      # Worker/dispatcher topology
config/recurring.yml                  # Cron schedules
config/initializers/solid_queue.rb    # Staging queue-name prefix
config/initializers/mission_control_jobs.rb  # Dashboard auth wiring
app/jobs/application_job.rb           # Base class
app/jobs/verify_pending_payments_job.rb
app/jobs/app_demo/                    # Demo jobs (6 files)
db/queue_migrate/                     # SolidQueue schema (created by `rails new`)
```
