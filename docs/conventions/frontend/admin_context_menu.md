---
title: "Admin Context Menu"
description: "Context-aware admin menu that shows different actions based on the current page"
category: conventions
applies_to: [admin, menu, context_menu, navigation, turbo_frame]
last_updated: 2026-04-01
---

# Admin Context Menu

## Concept

A context-aware floating menu in the admin panel that shows different actions depending on which page the admin is currently viewing. For example:
- On the Users index: "Export CSV", "Invite User"
- On a User show page: "Edit User", "Impersonate", "Reset Password"
- On the Dashboard: "Refresh Data", "View Logs"

The menu updates without a full page reload using Turbo Frames.

## Architecture

### File Structure

```
app/controllers/admin/
  menu_controller.rb              # Serves the menu content
app/views/admin/menu/
  show.html.erb                   # Menu frame wrapper
  _users_index.html.erb           # Menu items for users#index
  _users_show.html.erb            # Menu items for users#show
  _accounts_index.html.erb        # Menu items for accounts#index
  _default.html.erb               # Fallback menu items
app/javascript/controllers/
  admin_menu_controller.js        # Stimulus controller for show/hide
```

### Context Detection

The menu controller maps `controller_name` + `action_name` to a partial:

```ruby
module Admin
  class MenuController < AdminController
    def show
      @context = determine_context
      render partial: menu_partial_for(@context)
    end

    private

    def determine_context
      {
        controller: params[:context_controller],
        action: params[:context_action],
        id: params[:context_id]
      }
    end

    def menu_partial_for(context)
      partial = "admin/menu/#{context[:controller]}_#{context[:action]}"
      if lookup_context.exists?(partial, [], true)
        partial
      else
        "admin/menu/default"
      end
    end
  end
end
```

### Turbo Frame Integration

The admin layout includes a Turbo Frame that loads the menu:

```erb
<%# In the admin layout %>
<%= turbo_frame_tag "admin_context_menu",
      src: admin_menu_path(
        context_controller: controller_name,
        context_action: action_name,
        context_id: params[:id]
      ),
      loading: :lazy do %>
  <%# Loading placeholder or empty %>
<% end %>
```

Each admin page automatically triggers a menu update because the `src` URL changes with the controller/action context. Turbo replaces the frame content without reloading the page.

### Stimulus Controller

```javascript
// app/javascript/controllers/admin_menu_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["panel"]

  toggle() {
    this.panelTarget.classList.toggle("hidden")
  }

  // Close when clicking outside
  clickOutside(event) {
    if (!this.element.contains(event.target)) {
      this.panelTarget.classList.add("hidden")
    }
  }

  connect() {
    document.addEventListener("click", this.clickOutside.bind(this))
  }

  disconnect() {
    document.removeEventListener("click", this.clickOutside.bind(this))
  }
}
```

## UI Pattern

The menu appears as a fixed-position button (e.g., bottom-right corner) that slides up a panel of action items when clicked:

```erb
<div data-controller="admin-menu" class="fixed bottom-6 right-6 z-50">
  <button data-action="click->admin-menu#toggle"
          class="rounded-full bg-blue-600 text-white p-3 shadow-lg">
    <%= icon("dots-vertical") %>
  </button>

  <div data-admin-menu-target="panel"
       class="hidden absolute bottom-full right-0 mb-2 w-48 bg-white rounded-lg shadow-xl border">
    <%= turbo_frame_tag "admin_context_menu" do %>
      <%# Menu items loaded here %>
    <% end %>
  </div>
</div>
```

### Menu Item Partials

Each partial contains the actions for its context:

```erb
<%# app/views/admin/menu/_users_index.html.erb %>
<div class="py-1">
  <%= link_to "Export CSV", admin_users_path(format: :csv),
        class: "block px-4 py-2 text-sm hover:bg-gray-100" %>
  <%= link_to "Invite User", new_admin_user_path,
        class: "block px-4 py-2 text-sm hover:bg-gray-100" %>
</div>
```

## Adding New Context Actions

To add menu items for a new admin page:

1. Create a partial: `app/views/admin/menu/_{controller}_{action}.html.erb`
2. Add the action links
3. No controller changes needed — the naming convention handles routing

If no matching partial exists, the `_default.html.erb` partial is rendered.

## Rules

- **Name partials by convention**: `_{controller_name}_{action_name}.html.erb`
- **Keep partials small** — 3-5 actions max per context
- **Use the `icon()` helper** for consistent iconography
- **Don't duplicate navigation** — the context menu is for actions, not page links that belong in the sidebar
- **Fallback gracefully** — always have a `_default.html.erb` partial
