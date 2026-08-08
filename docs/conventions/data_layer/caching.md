# Caching


## Use `fresh_when` in controllers for HTTP caching on read-heavy pages

Returns `304 Not Modified` when the resource hasn't changed — skips view rendering entirely.

```ruby
# GOOD
class ArticlesController < ApplicationController
  def show
    @article = Article.find(params[:id])
    fresh_when @article
  end

  def index
    @articles = Article.published.order(updated_at: :desc)
    fresh_when @articles
  end
end
```

```ruby
# BAD — always re-renders, even when nothing changed
def show
  @article = Article.find(params[:id])
end
```

## Wrap expensive view partials in `cache` blocks — skip tiny fragments

Cache key auto-derives from `record.cache_key_with_version` (includes `updated_at`).

```ruby
# GOOD — expensive partial worth caching
<% cache @article do %>
  <%= render "article_content", article: @article %>
<% end %>
```

```ruby
# BAD — cache overhead exceeds rendering cost
<% cache @user do %>
  <span><%= @user.name %></span>
<% end %>
```

## Use Russian doll caching with `touch: true` for nested content

Nest cache blocks so inner fragments survive when outer ones expire. Add `touch: true` on `belongs_to` so child updates cascade to parent cache keys.

```ruby
# Model
class Comment < ApplicationRecord
  belongs_to :article, touch: true
end
```

```erb
<%# View — outer + inner cache blocks %>
<% cache @article do %>
  <h1><%= @article.title %></h1>
  <% @article.comments.each do |comment| %>
    <% cache comment do %>
      <%= render "comment", comment: comment %>
    <% end %>
  <% end %>
<% end %>
```

```ruby
# BAD — manual cache invalidation is fragile and easy to miss
belongs_to :project  # missing touch: true
after_save -> { Rails.cache.delete("project/#{project_id}") }
```

## Use `counter_cache: true` to avoid COUNT queries on displayed counts

Requires an integer column `{association}_count` on the parent table.

```ruby
# Model
class Comment < ApplicationRecord
  belongs_to :article, counter_cache: true
end

# Migration
add_column :articles, :comments_count, :integer, default: 0, null: false
```

```erb
<%# GOOD — reads cached column, no query %>
<%= @article.comments_count %> comments

<%# BAD — runs COUNT(*) on every render %>
<%= @article.comments.count %> comments
```

## Warm expensive caches in background jobs — never make the first user wait

```ruby
# GOOD — proactive warming
class WarmDashboardCacheJob < ApplicationJob
  def perform(account)
    data = DashboardQuery.new(account).compute_metrics
    Rails.cache.write("dashboard/#{account.id}", data, expires_in: 1.hour)
  end
end
```

```ruby
# BAD — first visitor after expiry gets a 3-second page load
@metrics = Rails.cache.fetch("dashboard/#{current_account.id}", expires_in: 1.hour) do
  DashboardQuery.new(current_account).compute_metrics
end
```

## Use Solid Cache (database-backed) — not Redis

No Redis dependency. Uses PostgreSQL, persists across deploys, handles LRU eviction automatically.

```ruby
# config/environments/production.rb
config.cache_store = :solid_cache_store
```

## Never cache these things

| Do not cache | Why |
|---|---|
| CSRF tokens, flash messages | Change every request |
| Tiny fragments (single field display) | Cache overhead > rendering cost |
| Per-user content without scoped keys | Memory explosion from per-user cache entries |

---

## Checklist

- [ ] Read-heavy show/index actions use `fresh_when`
- [ ] Expensive partials wrapped in `cache` blocks
- [ ] Nested content uses Russian doll caching (inner + outer `cache` blocks)
- [ ] Child models use `touch: true` on `belongs_to` for cache invalidation
- [ ] No manual `Rails.cache.delete` calls — use `touch: true` instead
- [ ] Frequently displayed counts use `counter_cache: true`
- [ ] Expensive computations warmed via background jobs
- [ ] Cache store is `:solid_cache_store` (not Redis)
- [ ] CSRF tokens, flash messages, and trivial fragments are never cached
