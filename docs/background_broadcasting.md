---
title: "Broadcasting System"
description: "Turbo Streams broadcasting over Action Cable with BackgroundBroadcastable concern"
category: application
applies_to: [broadcasting, turbo-streams, action-cable, websockets]
last_updated: 2026-03-13
---

# Broadcasting System

This document describes the Turbo Stream broadcasting system used for real-time UI updates in the application.

## Overview

The broadcasting system enables background jobs and services to push real-time updates to the browser using Turbo Streams over Action Cable. It is built on a layered architecture: a core `BackgroundBroadcastable` concern provides broadcast primitives, and domain-specific concerns or services extend it for feature-specific patterns.

## Infrastructure

### Action Cable (Solid Cable)

Action Cable handles WebSocket connections. This application uses **Solid Cable** (database-backed adapter) instead of Redis, keeping the infrastructure simpler.

**Configuration** (`config/cable.yml`):

| Environment | Adapter | Notes |
|-------------|---------|-------|
| Development | `solid_cable` | Same adapter as production for parity |
| Test | `test` | In-memory, no real WebSocket connections |
| Staging | `solid_cable` | Database-backed |
| Production | `solid_cable` | Database-backed, 1-day message retention |

Solid Cable stores messages in the database and polls at `0.1.seconds` intervals. No Redis dependency required.

### Turbo Streams (turbo-rails gem)

The `turbo-rails` gem provides the bridge between Action Cable and the DOM:

- **Server side**: `Turbo::StreamsChannel.broadcast_*_to` methods send updates over Action Cable
- **Client side**: `<turbo-stream-source>` elements (created by `turbo_stream_from`) subscribe to channels and apply DOM updates automatically

### Custom Turbo Stream Actions

**Location**: `app/javascript/custom_turbo_stream_actions.js`

Custom actions extend Turbo's built-in `append`, `replace`, `remove`, `update` actions:

| Action | Description | Ruby Helper |
|--------|-------------|-------------|
| `redirect_to` | Navigates browser to a URL via `window.location.href` | `broadcast_redirect(stream, path)` |
| `console_log` | Logs debug messages to browser console | `broadcast_log(stream, **data)` |
| `analytics_track` | Tracks PostHog event | Direct `broadcast_action` call |
| `analytics_identify` | Identifies user in PostHog | Direct `broadcast_action` call |
| `analytics_reset` | Resets PostHog session | Direct `broadcast_action` call |

### Adding Custom Actions

```javascript
// In custom_turbo_stream_actions.js
Turbo.StreamActions.my_action = function () {
  const value = this.getAttribute("my_attribute")
  // Do something with value
}
```

Use from Ruby:

```ruby
broadcast_action(stream, action: :my_action, attributes: { my_attribute: "value" })
```

---

## Core Concern: BackgroundBroadcastable

**Location**: `app/models/concerns/background_broadcastable.rb`

The single source of truth for all broadcast patterns in the application. Include this in jobs, services, or models that need to push real-time updates to the browser.

### Architecture

```
BackgroundBroadcastable (core - app/models/concerns/)
├── Low-level: broadcast_replace(stream, ...), broadcast_append(stream, ...), broadcast_remove(stream, ...)
├── High-level: broadcast_redirect(stream, url), broadcast_flash(stream, type, message)
├── Resource-scoped: broadcast_job_in_progress, broadcast_status_to_resource, broadcast_flash_to_resource
├── User-scoped: broadcast_flash_to_user, broadcast_success_to_user, broadcast_error_to_user
└── Debug: broadcast_log(stream, message)
```

### Including the Concern

```ruby
# In a background job
class ContentAnalysisJob < ApplicationJob
  include BackgroundBroadcastable

  def perform(post_id)
    post = Post.find(post_id)
    broadcast_job_in_progress(stream: post, target: "post_status_#{post.id}", ...)
  end
end

# In a service object
class ProgressBroadcaster
  include BackgroundBroadcastable

  def initialize(resource)
    @resource = resource
  end
end

# In a model
class Post < ApplicationRecord
  include BackgroundBroadcastable
end
```

### Low-Level Helpers

These are the primitives that all higher-level methods build on. The first argument is always the **stream** (an ActiveRecord object or string).

```ruby
# All methods take stream as the first argument — no implicit defaults

# Replace content at a DOM target
broadcast_replace(stream, target:, partial:, locals: {})

# Append content to a DOM target
broadcast_append(stream, target:, partial:, locals: {})

# Remove a DOM element
broadcast_remove(stream, target:)
```

### High-Level Helpers

```ruby
# Redirect the browser using the custom redirect_to Turbo action
broadcast_redirect(stream, url)

# Append a flash notification to the flash container
broadcast_flash(stream, type, message)

# Log to browser console (development debugging)
broadcast_log(stream, message)
```

### Admin-Specific Helpers

```ruby
# Show a pulsing "job in progress" indicator
broadcast_job_in_progress(stream:, target:, title:, message:)

# Update a resource's status section (auto-generates target ID from resource)
broadcast_status_to_resource(resource, feature:, partial:, locals:)

# Flash message scoped to a resource's stream
broadcast_flash_to_resource(resource, type, message)
```

### User-Scoped Helpers

For admin updates that should only be visible to the admin user who triggered the action:

```ruby
# Flash message scoped to a specific user
broadcast_flash_to_user(user, type, message)
broadcast_success_to_user(user, message)
broadcast_error_to_user(user, message)
```

This requires the admin layout to subscribe to the current user's stream:

```erb
<%# In layouts/admin.html.erb %>
<%= turbo_stream_from current_user if logged_in? %>
```

### Debug Logging

All broadcast calls automatically log to the browser console in development (or when `BROADCAST_DEBUG=1`):

```ruby
# Automatic — every broadcast_replace, broadcast_append, etc. sends a console_log action
# Manual logging:
broadcast_log(stream, action: :custom_event, details: "something happened")
```

---

## Stream Names and Signing

### Use Resources, Not Strings

Rails signs stream names for security. When you pass an ActiveRecord object, Rails generates a signed stream name automatically:

```ruby
# CORRECT — Rails generates signed stream name
stream = @post
broadcast_replace(stream, target: "post_status_#{@post.id}", ...)

# CORRECT — in views
<%= turbo_stream_from @post %>

# AVOID — loses Rails security, must match exactly
stream = "post_#{@post.id}"
```

### Compound Streams

For multiple features on the same resource, use compound stream names:

```ruby
# View
<%= turbo_stream_from @account, "notifications" %>

# Job
broadcast_replace([@account, "notifications"], target: "...", ...)
```

### Stream Scoping & Security

Choosing the right stream scope prevents data leaking between users:

| Scope | Example | Who Receives |
|-------|---------|-------------|
| User-scoped | `broadcast_flash_to_user(user, ...)` | Only that user |
| Resource-scoped | `broadcast_status_to_resource(@post, ...)` | Anyone viewing @post's page |
| Named stream | `broadcast_flash(:demo, ...)` | Anyone subscribed to `:demo` |

**Rule**: Never broadcast user-specific data (notifications, personal results, chat messages) to a named or global stream. Use `broadcast_flash_to_user` or scope to the resource the user owns.

---

## View Setup

### Subscribe to a Stream

```erb
<%# Subscribe to a resource's stream %>
<%= turbo_stream_from @post %>

<%# Subscribe to a compound stream %>
<%= turbo_stream_from @account, "sync_status" %>

<%# Subscribe to a named stream (use sparingly — no access control) %>
<%= turbo_stream_from :demo_messages %>
```

### Target Elements

Ensure DOM elements have IDs that match the `target:` parameter in broadcast calls:

```erb
<div id="post_status_<%= @post.id %>">
  <%= render "posts/status", post: @post %>
</div>
```

### Wrapper IDs in Partials (Critical)

Partials used with `broadcast_replace` **must** include a wrapper div with the target ID. Without this, the first broadcast removes the target element and all subsequent broadcasts fail silently.

```erb
<%# app/views/admin/posts/_status.html.erb %>
<div id="post_status_<%= post.id %>">
  <dl class="stats">
    <div>
      <dt>Status</dt>
      <dd><%= post.status %></dd>
    </div>
    <div>
      <dt>Updated</dt>
      <dd><%= post.updated_at&.strftime("%b %d, %Y") || "Never" %></dd>
    </div>
  </dl>
</div>
```

### Flash Message Container

The admin layout includes a flash container that broadcast flash messages append to:

```erb
<%# In the layout %>
<div id="flash_messages" class="fixed top-4 right-4 z-50 space-y-2">
  <%# Flash messages appended here by broadcast_flash %>
</div>
```

---

## Common Patterns

### Background Job with Progress Updates

The most common pattern: a job broadcasts its progress as it works.

```ruby
class ContentAnalysisJob < ApplicationJob
  include BackgroundBroadcastable

  queue_as :default

  def perform(post_id)
    post = Post.find(post_id)

    # 1. Show progress indicator
    broadcast_job_in_progress(
      stream: post,
      target: "post_analysis_status_#{post.id}",
      title: "Analyzing Content",
      message: "Processing #{post.title}..."
    )

    # 2. Do the work
    result = ContentAnalyzer.new(post).analyze!

    # 3. Update the status section with results
    post.reload
    broadcast_status_to_resource(post,
      feature: "analysis_status",
      partial: "admin/posts/analysis_status",
      locals: { post: post }
    )

    # 4. Show success flash
    broadcast_flash_to_resource(post, :success,
      "Analysis complete. #{result[:sections_analyzed]} sections processed.")
  end
end
```

### Controller Triggering a Job

The controller queues the job. The job handles all broadcasting.

```ruby
class Admin::PostsController < Admin::BaseController
  def analyze
    ContentAnalysisJob.perform_later(@post.id)

    respond_to do |format|
      format.turbo_stream { head :ok }
      format.html { redirect_to admin_post_path(@post), notice: "Analysis started." }
    end
  end
end
```

### View for the Above Pattern

```erb
<%# app/views/admin/posts/show.html.erb %>
<%= turbo_stream_from @post %>

<section class="card">
  <h2>Content Analysis</h2>

  <div id="post_analysis_status_<%= @post.id %>">
    <%= render "admin/posts/analysis_status", post: @post %>
  </div>

  <%= button_to "Analyze",
      analyze_admin_post_path(@post),
      method: :post,
      class: "btn btn-primary" %>
</section>
```

### Error Handling in Jobs

When a job fails, broadcast the error state to the UI:

```ruby
class ContentAnalysisJob < ApplicationJob
  include BackgroundBroadcastable

  discard_on ContentAnalyzer::AnalysisError do |job, error|
    post = Post.find(job.arguments.first)

    Rails.logger.error "Analysis failed for Post #{post.id}: #{error.message}"

    Turbo::StreamsChannel.broadcast_replace_to(
      post,
      target: "post_analysis_status_#{post.id}",
      partial: "admin/shared/error_message_wrapper",
      locals: {
        wrapper_id: "post_analysis_status_#{post.id}",
        title: "Analysis Failed",
        message: error.message
      }
    )
  end

  def perform(post_id)
    # ...
  end
end
```

**Note**: The `discard_on` block cannot use instance methods (like `broadcast_replace`) because it runs in a class context. Use `Turbo::StreamsChannel` directly.

### Model-Level Broadcasting

For simple CRUD broadcasting (create/update/delete auto-broadcast to subscribers), use `broadcasts_to` in the model:

```ruby
class Post < ApplicationRecord
  # Broadcasts create/update/destroy to all subscribers of the :posts stream
  broadcasts_to ->(post) { :posts }
end
```

```erb
<%# View subscribes to the stream %>
<%= turbo_stream_from :posts %>

<%# New posts will be appended, updates will replace, destroys will remove %>
<div id="posts">
  <%= render @posts %>
</div>
```

This is useful for simple real-time lists (like a chat or activity feed) where you want automatic broadcasting on every save. For more control, use `BackgroundBroadcastable` explicitly.

### Service Object Broadcasting

For complex multi-step operations, wrap broadcasting in a service:

```ruby
class ProgressBroadcaster
  include BackgroundBroadcastable

  def initialize(account, operation)
    @account = account
    @operation = operation
    @stream = [@account, "progress"]
  end

  def broadcast_analyzing(item)
    broadcast_replace(@stream,
      target: "progress_current_item",
      partial: "shared/progress_item",
      locals: { item: item, status: :analyzing }
    )
  end

  def broadcast_item_complete(item)
    broadcast_append(@stream,
      target: "progress_completed_items",
      partial: "shared/completed_item",
      locals: { item: item }
    )
  end

  def broadcast_operation_complete
    broadcast_redirect(@stream, "/accounts/#{@account.id}/results")
  end
end
```

Usage from a job:

```ruby
class BatchProcessJob < ApplicationJob
  def perform(account_id, operation_id)
    account = Account.find(account_id)
    operation = Operation.find(operation_id)
    broadcaster = ProgressBroadcaster.new(account, operation)

    operation.items.each do |item|
      broadcaster.broadcast_analyzing(item)
      item.process!
      broadcaster.broadcast_item_complete(item)
    end

    broadcaster.broadcast_operation_complete
  end
end
```

---

## Shared Partials

### Job In Progress

**Location**: `app/views/admin/shared/_job_in_progress.html.erb`

A pulsing indicator shown while a background job runs. Accepts `wrapper_id`, `title`, and `message` locals.

```erb
<div id="<%= wrapper_id %>" class="bg-blue-50 border border-blue-200 rounded-md p-4 animate-pulse">
  <div class="flex items-center">
    <svg class="animate-spin h-5 w-5 text-blue-600 mr-3"><!-- spinner --></svg>
    <div>
      <h3 class="text-sm font-medium text-blue-800"><%= title %></h3>
      <p class="mt-1 text-sm text-blue-700"><%= message %></p>
    </div>
  </div>
</div>
```

### Error Message

**Location**: `app/views/admin/shared/_error_message_wrapper.html.erb`

Shows an error state with optional retry. Accepts `wrapper_id`, `title`, and `message` locals.

### Flash Message

**Location**: `app/views/admin/shared/_flash_message.html.erb`

Auto-dismissing notification using `notification_controller`. Accepts `type`, `message`, and `auto_hide` locals.

---

## Target ID Naming Conventions

### Pattern

Target IDs follow: `{model}_{feature}_{id}`

| Example | Model | Feature | ID |
|---------|-------|---------|-----|
| `post_analysis_status_42` | post | analysis_status | 42 |
| `account_sync_status_7` | account | sync_status | 7 |
| `user_notification_settings_15` | user | notification_settings | 15 |

### Using `dom_id`

In views, prefer the Rails `dom_id` helper:

```erb
<div id="<%= dom_id(@post, :analysis_status) %>">
```

The `broadcast_status_to_resource` helper auto-generates this pattern:

```ruby
# Generates target: "post_analysis_status_42"
broadcast_status_to_resource(post, feature: "analysis_status", ...)
```

---

## Testing

### Stubbing Broadcasts

In unit and job specs, stub the Turbo channel to prevent actual WebSocket calls:

```ruby
before do
  allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
  allow(Turbo::StreamsChannel).to receive(:broadcast_action_to)
  allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
  allow(Turbo::StreamsChannel).to receive(:broadcast_remove_to)
end
```

### Verifying Broadcasts

```ruby
it "broadcasts status update on completion" do
  perform_enqueued_jobs do
    ContentAnalysisJob.perform_later(post.id)
  end

  expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
    post,
    target: "post_analysis_status_#{post.id}",
    partial: "admin/posts/analysis_status",
    locals: { post: post }
  )
end
```

### Testing Custom Actions

```ruby
it "broadcasts redirect after completion" do
  perform_enqueued_jobs do
    BatchProcessJob.perform_later(account.id)
  end

  expect(Turbo::StreamsChannel).to have_received(:broadcast_action_to).with(
    [account, "progress"],
    action: :redirect_to,
    target: nil,
    attributes: { redirect_to: "/accounts/#{account.id}/results" }
  )
end
```

### Testing Flash Broadcasts

```ruby
it "broadcasts success flash" do
  perform_enqueued_jobs do
    ContentAnalysisJob.perform_later(post.id)
  end

  expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
    post,
    target: "flash_messages",
    partial: "admin/shared/flash_message",
    locals: hash_including(type: "success")
  )
end
```

### System Specs

For end-to-end testing with real WebSocket connections:

```ruby
RSpec.describe "Content Analysis", type: :system do
  it "shows progress and completion" do
    post = create(:post, title: "Test Post")
    visit admin_post_path(post)

    click_button "Analyze"

    within "#post_analysis_status_#{post.id}" do
      expect(page).to have_content("Analyzing Content")
      expect(page).to have_css(".animate-pulse")
    end

    perform_enqueued_jobs

    within "#post_analysis_status_#{post.id}" do
      expect(page).to have_content("Status")
      expect(page).not_to have_css(".animate-pulse")
    end

    within "#flash_messages" do
      expect(page).to have_content("Analysis complete")
    end
  end
end
```

---

## Debugging

### Check Stream Subscriptions

Open browser DevTools console and look for:

```
Turbo.StreamChannel: Connected to ...
```

### Verify Target Elements

Use browser inspector to ensure target IDs match between:
1. The DOM element `id` attribute
2. The `target:` parameter in broadcast calls
3. The wrapper `id` in the partial being rendered

### Enable Broadcast Logging

In development, broadcast debug logging is enabled by default. In other environments, set:

```bash
BROADCAST_DEBUG=1
```

All broadcasts will log to the browser console with timestamps and details.

### Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| First broadcast works, subsequent ones fail | Missing wrapper ID in partial | Add `id="target_id"` to the partial's outer div |
| No updates received in browser | Not subscribed to stream | Add `turbo_stream_from @resource` to the view |
| Wrong content displayed after broadcast | Stale data in job | Call `resource.reload` before broadcasting completion |
| Broadcasts work in dev, not in production | Solid Cable not configured | Verify `cable.yml` has `solid_cable` adapter for production |
| User-scoped flash not appearing | Missing user stream subscription | Add `turbo_stream_from current_user` to admin layout |
| `discard_on` can't call `broadcast_replace` | Block runs in class context | Use `Turbo::StreamsChannel.broadcast_replace_to` directly |

---

## Performance Considerations

### Broadcast Frequency

- Avoid broadcasting in tight loops. Batch updates when possible.
- Consider debouncing rapid updates (e.g., progress bars updating every 100ms).
- Each broadcast is a database write (Solid Cable) plus WebSocket push.

### WebSocket Connections

- Each `turbo_stream_from` creates a WebSocket subscription.
- Use **one stream per resource**, not per feature, when possible.
- The admin layout subscribes to `current_user` for user-scoped flashes -- this is one connection shared across all admin pages.

### Solid Cable Retention

Messages are retained for 1 day by default. Old messages are automatically cleaned up. Adjust `message_retention` in `cable.yml` if needed.

---

## How It All Fits Together

```
User clicks "Analyze" button
    │
    ▼
Controller queues ContentAnalysisJob
    │
    ▼
Job starts, includes BackgroundBroadcastable
    │
    ├── broadcast_job_in_progress(stream: @post, ...)
    │       │
    │       ▼
    │   Turbo::StreamsChannel.broadcast_replace_to(@post, ...)
    │       │
    │       ▼
    │   Solid Cable stores message in DB
    │       │
    │       ▼
    │   Action Cable polls, pushes to WebSocket
    │       │
    │       ▼
    │   Browser's <turbo-stream-source> receives update
    │       │
    │       ▼
    │   Turbo replaces #post_analysis_status_42 with pulsing indicator
    │
    ├── (does actual work)
    │
    ├── broadcast_status_to_resource(@post, ...)
    │       └── Same pipeline → replaces indicator with results
    │
    └── broadcast_flash_to_resource(@post, :success, "Done!")
            └── Same pipeline → appends flash to #flash_messages
```

---

## Related Documentation

- `docs/conventions/hotwire/turbo_streams.md` -- Turbo Stream best practices (replace vs update, DOM ID stability)
- `docs/conventions/hotwire/background_broadcast_updates.md` -- Full implementation pattern with step-by-step walkthrough
- `docs/conventions/integrations/solid_queue_patterns.md` -- Background job patterns (queuing, retries, error handling)
- [Turbo Handbook - Streams](https://turbo.hotwired.dev/handbook/streams) -- Official Turbo Streams documentation
- [Solid Cable README](https://github.com/rails/solid_cable) -- Database-backed Action Cable adapter
