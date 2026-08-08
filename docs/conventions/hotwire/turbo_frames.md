# Turbo Frames


## One response updates one frame -- use Turbo Streams for multi-region updates

A Turbo Frame response can only replace the single frame that initiated the request. If you need to update multiple DOM regions (prepend a row AND update a counter AND remove empty state), use Turbo Streams instead.

## Always match frame IDs between request and response

Mismatched IDs silently fail -- no error, no warning, nothing renders.

```erb
<%# GOOD -- same dom_id on show and edit partials %>
<%= turbo_frame_tag dom_id(record) do %>
  <span><%= record.name %></span>
  <%= link_to "Edit", edit_record_path(record) %>
<% end %>

<%# edit partial -- SAME frame ID %>
<%= turbo_frame_tag dom_id(record) do %>
  <%= form_with model: record do |f| %>
    <%= f.text_field :name, autofocus: true %>
    <%= f.submit "Save" %>
    <%= link_to "Cancel", record_path(record) %>
  <% end %>
<% end %>
```

```erb
<%# BAD -- different IDs, Turbo cannot match %>
<%= turbo_frame_tag "record_show" do %>...<% end %>
<%= turbo_frame_tag "record_edit" do %>...<% end %>
```

## Use `data-turbo-frame="_top"` to break out of a frame

Links inside a frame that should trigger full-page navigation:

```erb
<%= turbo_frame_tag dom_id(record) do %>
  <span><%= record.name %></span>
  <%= link_to "View full page", record_path(record), data: { turbo_frame: "_top" } %>
<% end %>
```

## Use `animate-pulse` skeleton placeholders for lazy-loaded frames

Always provide a placeholder inside lazy frames. Use Tailwind `animate-pulse` skeletons, never spinners.

```erb
<%# GOOD -- skeleton placeholder %>
<%= turbo_frame_tag "recent_activity",
    src: recent_activity_path, loading: :lazy do %>
  <div class="animate-pulse p-4 space-y-2">
    <div class="h-4 bg-gray-200 rounded w-3/4"></div>
    <div class="h-4 bg-gray-200 rounded w-1/2"></div>
  </div>
<% end %>
```

```erb
<%# BAD -- empty frame, user sees nothing %>
<%= turbo_frame_tag "recent_activity",
    src: recent_activity_path, loading: :lazy %>
```

## Use the reveal controller for content that loads on user interaction

`loading: :lazy` loads when scrolled into view. For tab content or accordion panels that should load only on click, use the `reveal_controller` with `data-reveal-src`:

```erb
<div data-controller="reveal" data-reveal-default-value="overview">
  <nav>
    <a href="#" data-action="click->reveal#match"
       data-reveal-match-param="overview">Overview</a>
    <a href="#" data-action="click->reveal#match"
       data-reveal-match-param="details">Details</a>
  </nav>

  <div data-reveal-target="content" data-reveal-match-value="overview">
    <p>Static content, always available.</p>
  </div>

  <div data-reveal-target="content" data-reveal-match-value="details"
       class="hidden" data-reveal-src="/records/1/details">
    <turbo-frame id="record_details">
      <div class="animate-pulse p-4">Loading...</div>
    </turbo-frame>
  </div>
</div>
```

The backend renders a standard Turbo Frame response -- no knowledge of the reveal controller needed.

## Add `data-turbo-action="advance"` for bookmarkable frame interactions

Use on sortable table headers, tab navigation, and pagination links:

```erb
<%= turbo_frame_tag "users_table" do %>
  <table>
    <thead>
      <tr>
        <th><%= link_to "Name", admin_users_path(sort: "name", dir: next_dir),
                data: { turbo_action: "advance" } %></th>
      </tr>
    </thead>
    <tbody><%= render @users %></tbody>
  </table>
  <%= render "shared/pagination", pagy: @pagy %>
<% end %>
```

## Use CSS `turbo-frame[busy]` for loading states

Turbo auto-sets `[busy]` during requests: `turbo-frame[busy] { opacity: 0.5; }`

## Use `<dialog>` + frame for modal forms -- errors re-render in frame, success redirects

```erb
<dialog id="new-record-dialog">
  <%= turbo_frame_tag "new_record_form" do %>
    <%= form_with model: Record.new,
        data: { action: "turbo:submit-end->dialog#closeOnSuccess" } do |f| %>
      <%= f.text_field :name %>
      <%= f.submit "Create" %>
    <% end %>
  <% end %>
</dialog>
```

```ruby
def create
  @record = Record.new(record_params)
  if @record.save
    redirect_to @record   # 303 -- breaks out of frame
  else
    render :new, status: :unprocessable_content  # 422 -- re-renders in frame
  end
end
```

## Redirect to full page from inside a Turbo Frame

### The problem

Forms inside Turbo Frames cannot redirect to a full page after submission. The redirect response loads inside the frame instead of navigating the whole page. This breaks flows where a modal or slideout form should navigate away after success.

### Solution 1: Custom `redirect_to` Turbo Stream action

The template includes a custom Turbo Stream action registered in `app/javascript/custom_turbo_stream_actions.js`:

```javascript
// Already registered in the template
Turbo.StreamActions.redirect_to = function () {
  const url = this.getAttribute("url")
  if (url) window.location.href = url
}
```

From a controller, render a Turbo Stream response that triggers the redirect:

```ruby
def create
  @record = Record.new(record_params)
  if @record.save
    render turbo_stream: helpers.turbo_stream_action_tag(:redirect_to, url: record_path(@record))
  else
    render :new, status: :unprocessable_content
  end
end
```

### Solution 2: Broadcast redirect from a background job

The `BackgroundBroadcastable` concern provides a `broadcast_redirect` helper for jobs that need to navigate the user after async work completes:

```ruby
class ProcessingJob < ApplicationJob
  include BackgroundBroadcastable

  def perform(record_id, user_id)
    record = Record.find(record_id)
    record.process!

    # Navigate the user's browser to the result page
    broadcast_redirect(user_id, record_path(record))
  end
end
```

This broadcasts a `redirect_to` Turbo Stream action over Action Cable to the user's stream.

### Solution 3: `data-turbo-frame="_top"` on the form

The simplest approach when you do not need broadcast support:

```erb
<%= turbo_frame_tag "new_record_form" do %>
  <%= form_with model: Record.new, data: { turbo_frame: "_top" } do |f| %>
    <%= f.text_field :name %>
    <%= f.submit "Create" %>
  <% end %>
<% end %>
```

This tells Turbo to treat the form's response as a full-page navigation. The controller can use a standard `redirect_to` and it works.

**Limitation:** This does not work for broadcast-initiated redirects (background jobs). Use the custom Turbo Stream action for those.

### When to use which

| Scenario | Approach |
|----------|----------|
| Form in modal/slideout, simple redirect after save | `data-turbo-frame="_top"` |
| Form in frame, controller needs conditional frame vs full-page response | Custom `redirect_to` Turbo Stream action |
| Background job needs to navigate the user | `broadcast_redirect` from `BackgroundBroadcastable` |

---

## Checklist

- [ ] Frame IDs match between requesting page and response (use `dom_id`)
- [ ] Links that need full-page nav have `data-turbo-frame="_top"`
- [ ] Lazy frames have `animate-pulse` skeleton placeholders
- [ ] Tab/accordion content uses reveal controller, not `loading: :lazy`
- [ ] Sortable/paginated frame links use `data-turbo-action="advance"`
- [ ] Modal forms use `<dialog>` + `turbo_frame_tag` pattern
- [ ] Sort columns validated against server-side allowlist
- [ ] Full-page redirects from frames use the `redirect_to` Turbo Stream action or `data-turbo-frame="_top"`
