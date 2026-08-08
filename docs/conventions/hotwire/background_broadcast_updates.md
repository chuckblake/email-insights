# Background Broadcast Updates


## Architecture: Controller queues job, job broadcasts everything

```
Browser -> Controller -> Job (perform_later)
                          |-- broadcast "in progress"
                          |-- do work
                          |-- broadcast completion (or error)
Browser <-- Turbo Stream --|
```

## Never broadcast from both controller and job -- jobs own all broadcasts

The controller validates, queues, and returns. The job broadcasts progress, completion, and errors.

```ruby
# BAD -- controller AND job both broadcast "starting" (duplicate)
def sync_data
  broadcast_job_started(@account, feature: "sync_status", ...)
  DataSyncJob.perform_later(@account.id)
end

# GOOD -- controller just queues
def sync_data
  if @account.external_url.blank?
    redirect_to admin_account_path(@account),
      alert: "Add an external URL before syncing."
    return
  end
  DataSyncJob.perform_later(@account.id)
end
```

## Include `BackgroundBroadcastable` in jobs for broadcast helpers

Location: `app/models/concerns/background_broadcastable.rb`

The concern includes `ActionView::RecordIdentifier`, so `dom_id` is available in any class that includes it. Always use `dom_id(resource, :feature)` to generate target IDs — never manually construct strings like `"sync_status_account_#{id}"`, which can drift from the view's `dom_id` output and cause silent broadcast failures.

| Helper | Purpose |
|--------|---------|
| `broadcast_job_in_progress(stream:, target:, title:, message:)` | Show spinner/progress |
| `broadcast_status_to_resource(resource, feature:, partial:, locals:)` | Update feature section |
| `broadcast_flash_to_user(user, type, message)` | Flash scoped to one user |
| `broadcast_flash_to_resource(resource, type, message)` | Flash scoped to resource viewers |
| `broadcast_replace(stream, target:, partial:, locals:)` | Replace DOM element |

```ruby
class DataSyncJob < ApplicationJob
  include BackgroundBroadcastable

  discard_on DataSyncer::SyncFailedError do |job, error|
    account = Account.find(job.arguments.first)
    broadcast_status_to_resource(account,
      feature: "sync_status",
      partial: "admin/shared/error_message_wrapper",
      locals: { wrapper_id: dom_id(account, :sync_status),
                title: "Sync Failed", message: error.message })
  end

  retry_on Net::ReadTimeout, wait: :exponentially_longer

  def perform(account_id)
    account = Account.find(account_id)

    broadcast_job_in_progress(stream: account,
      target: "account_sync_status_#{account.id}",
      title: "Syncing Data", message: "Syncing #{account.external_url}...")

    result = DataSyncer.new(account).sync!
    account.reload

    broadcast_status_to_resource(account, feature: "sync_status",
      partial: "admin/accounts/sync_status", locals: { account: account })
    broadcast_flash_to_resource(account, :success,
      "Sync complete. #{result[:count]} records updated.")
  end
end
```

## Partials that receive broadcasts MUST include their own wrapper div with the target ID

Without the wrapper, the first broadcast works but subsequent ones fail silently (target element disappears).

```erb
<%# GOOD -- wrapper ID included in partial %>
<%# app/views/admin/accounts/_sync_status.html.erb %>
<div id="account_sync_status_<%= account.id %>">
  <dl class="stats">
    <dt>Last Sync</dt>
    <dd><%= account.sync_summary[:last_run_at] || "Never" %></dd>
  </dl>
</div>
```

```erb
<%# BAD -- no wrapper, second broadcast fails silently %>
<dl class="stats">
  <div>Count: <%= count %></div>
</dl>
```

## Always use resource objects for streams, never strings

```ruby
# GOOD -- signed stream
broadcast_replace(@account, target: "sync_status_#{@account.id}", ...)

# BAD -- unsigned, insecure
broadcast_replace("account_#{@account.id}", target: "sync_status_#{@account.id}", ...)
```

## Use `discard_on` with specific exceptions, `retry_on` for transient failures

```ruby
# GOOD
discard_on DataSyncer::SyncFailedError do |job, error|
  # Broadcast error state to UI
end
retry_on Net::ReadTimeout, wait: :exponentially_longer

# BAD -- swallows everything including syntax errors
discard_on StandardError do |job, error| ... end
```

## Wrap broadcast calls in rescue so failures never crash the job

```ruby
def broadcast_completion(record)
  broadcast_replace(record, target: "record-status",
    partial: "records/status", locals: { record: record })
rescue StandardError => e
  Rails.logger.warn "[#{self.class.name}] broadcast failed: #{e.message}"
end
```

## Use model callbacks for simple real-time, job concern for complex workflows

```ruby
# Simple: model callback
class Comment < ApplicationRecord
  after_create_commit -> {
    broadcast_prepend_to(post, target: "comments", partial: "comments/comment")
  }
end

# Complex (progress tracking, multi-step): job with BackgroundBroadcastable
class DataSyncJob < ApplicationJob
  include BackgroundBroadcastable
  # ...
end
```

## Shared partials in `app/views/admin/shared/`

- `_job_in_progress.html.erb` -- spinner with title/message (`animate-pulse`)
- `_error_message_wrapper.html.erb` -- red error box
- `_flash_message.html.erb` -- auto-dismissing notification via Stimulus

---

## Checklist

- [ ] Only the job broadcasts -- controller just queues
- [ ] Job includes `BackgroundBroadcastable`
- [ ] Stream uses resource objects, not strings
- [ ] Broadcast partials include wrapper div with target ID
- [ ] `discard_on` uses specific exception classes, never `StandardError`
- [ ] `retry_on` for transient failures (network timeouts)
- [ ] Broadcast calls wrapped in rescue
- [ ] Target IDs use `dom_id(resource, :feature)` — never manual string construction
- [ ] Views and jobs produce matching target IDs via shared `dom_id` calls
