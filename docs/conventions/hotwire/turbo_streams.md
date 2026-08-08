# Turbo Streams


## Scope streams to the narrowest audience using resource objects

Never use string-based stream names for user-specific data. Rails auto-signs resource-based streams.

| Scope | Pattern | Use For |
|-------|---------|---------|
| User-scoped | `turbo_stream_from current_user` | Notifications, background job results |
| Resource-scoped | `turbo_stream_from @record` | Status updates on show pages |
| Compound | `turbo_stream_from @record, "feature"` | Feature-specific updates within a resource |
| Named | `turbo_stream_from :channel_name` | Public feeds only (no access control) |

```ruby
# GOOD -- signed, scoped to user
broadcast_flash_to_user(user, :success, "Your export is ready!")

# BAD -- anyone subscribed sees this
broadcast_flash("admin", :success, "Your export is ready!")
```

```ruby
# GOOD -- resource object (signed)
broadcast_replace(@account, target: "sync_status_#{@account.id}", ...)

# BAD -- string stream (unsigned, insecure)
broadcast_replace("account_#{@account.id}", target: "sync_status_#{@account.id}", ...)
```

## Never put global streams in the layout -- subscribe per-page via `content_for`

```erb
<%# application.html.erb -- yields block, no global subscriptions %>
<%= yield :turbo_streams %>
<div id="modal"></div>

<%# admin layout -- user-scoped for job notifications %>
<%= turbo_stream_from current_user if logged_in? %>
<%= yield :turbo_streams %>
```

```erb
<%# In the specific view that needs it %>
<% content_for :turbo_streams do %>
  <%= turbo_stream_from @project %>
<% end %>

<%# Conditional subscription %>
<% content_for :turbo_streams do %>
  <% if @profile&.in_progress? %>
    <%= turbo_stream_from @startup, "analysis" %>
  <% end %>
<% end %>
```

## Use `update` for content-only changes, `replace` for full component swaps

- **`update`** -- preserves the target element, changes inner content. For counters, status text.
- **`replace`** -- swaps the entire element. Partial must render the same DOM ID.

```erb
<%# update: outer div persists, only badge changes %>
<%= turbo_stream.update "unread_count" do %>
  <span class="badge"><%= @count %></span>
<% end %>

<%# replace: entire row swapped, partial includes matching DOM ID %>
<%= turbo_stream.replace dom_id(@coupon) do %>
  <%= render "coupon_row", coupon: @coupon %>
<% end %>
```

## Respond with turbo_stream on success (200), render form on failure (422)

Turbo only processes stream responses for 2xx status codes. For forms in frames/panels:

```ruby
# GOOD -- dual response pattern
def create
  @coupon = StripeCoupon.new(coupon_params)
  if @coupon.create_on_stripe!
    respond_to do |format|
      format.turbo_stream  # renders create.turbo_stream.erb
      format.html { redirect_to admin_stripe_coupons_path }
    end
  else
    render :new, status: :unprocessable_content  # 422 -- re-renders form in frame
  end
end
```

```erb
<%# create.turbo_stream.erb -- only runs on success %>
<%= turbo_stream.remove "coupons_empty_state" %>
<%= turbo_stream.prepend "coupons_table_body" do %>
  <%= render "coupon_row", coupon: @stripe_coupon %>
<% end %>
```

```ruby
# BAD -- trying to stream errors (Turbo ignores 422 stream responses)
respond_to do |format|
  format.turbo_stream do
    if @record.save
      render turbo_stream: turbo_stream.prepend(...)
    else
      render turbo_stream: turbo_stream.replace("form", ...),
             status: :unprocessable_content  # ignored by Turbo
    end
  end
end
```

## Extract row partials with DOM IDs -- one source of truth for index and streams

```erb
<%# index.html.erb %>
<div class="admin-table__body" id="coupons_table_body">
  <% @coupons.each do |coupon| %>
    <%= render "coupon_row", coupon: coupon %>
  <% end %>
</div>

<%# _coupon_row.html.erb -- same partial used by both index and stream %>
<div class="admin-table__row" id="<%= dom_id(coupon) %>">
  ...
</div>

<%# create.turbo_stream.erb %>
<%= turbo_stream.prepend "coupons_table_body" do %>
  <%= render "coupon_row", coupon: @coupon %>
<% end %>
```

## Prefer native Turbo events over custom stream actions

Custom stream actions require JS registration and break the declarative convention.

```erb
<%# BAD -- custom stream action to close a panel %>
<%= turbo_stream.action :close_panel, "slideout_panel" %>
```

```erb
<%# GOOD -- native turbo:submit-end triggers Stimulus %>
<%= form_with model: resource,
    data: { action: "turbo:submit-end->slideout-panel#closeOnSuccess" } do |f| %>
```

```javascript
// slideout_panel_controller.js
closeOnSuccess(event) {
  if (event.detail.success) this.close()
}
```

| Event | Use For |
|-------|---------|
| `turbo:submit-end` | Close panels, reset forms after submission |
| `turbo:frame-load` | Post-load initialization |
| `turbo:before-stream-render` | Custom stream rendering (animations) |

## Use model callbacks for simple real-time list updates

```ruby
class Message < ApplicationRecord
  after_create_commit { broadcast_prepend_to conversation, target: "messages" }
  after_destroy_commit { broadcast_remove_to conversation }
end
```

---

## Checklist

- [ ] Streams scoped to resource objects, not strings
- [ ] No global stream subscriptions in layout
- [ ] Per-page subscriptions use `content_for :turbo_streams`
- [ ] Success uses `format.turbo_stream` (200), failure uses `render :action, status: :unprocessable_content` (422)
- [ ] Row partials have DOM IDs and are shared between index views and stream templates
- [ ] Empty state elements have IDs for stream `remove`
- [ ] Native Turbo events used instead of custom stream actions
- [ ] `dom_id` used consistently between views and broadcasts
