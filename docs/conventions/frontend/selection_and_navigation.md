# Selection and Navigation


## Keep tab and panel targets in the same order — tab 0 maps to panel 0

The `tabs_controller` switches panels by index. Mismatched order causes wrong content display.

```erb
<%# GOOD — tabs and panels in matching order %>
<div data-controller="tabs"
     data-tabs-active-class="admin-button--primary"
     data-tabs-inactive-class="admin-button--secondary">
  <div class="flex gap-2 mb-4">
    <button data-tabs-target="tab" data-action="tabs#switch"
            data-tabs-index-param="0"
            class="admin-button admin-button--primary admin-button--sm">Overview</button>
    <button data-tabs-target="tab" data-action="tabs#switch"
            data-tabs-index-param="1"
            class="admin-button admin-button--secondary admin-button--sm">Details</button>
  </div>

  <div data-tabs-target="panel">Overview content</div>
  <div data-tabs-target="panel" class="hidden">Details content</div>
</div>

<%# BAD — mismatched order %>
<button data-tabs-target="tab" data-tabs-index-param="0">Users</button>
<button data-tabs-target="tab" data-tabs-index-param="1">Accounts</button>
<div data-tabs-target="panel">Accounts content (WRONG — this is panel 0)</div>
<div data-tabs-target="panel" class="hidden">Users content</div>
```

## Always add `class="hidden"` on non-default tab panels

Without it, all panels flash visible before JavaScript connects.

```erb
<%# BAD — flash of all content on page load %>
<div data-tabs-target="panel">Panel 0</div>
<div data-tabs-target="panel">Panel 1 — should have class="hidden"</div>
```

## Use Stimulus classes API to customize tab active/inactive styles

```erb
<%# Start on tab 1 with custom styles %>
<div data-controller="tabs"
     data-tabs-index-value="1"
     data-tabs-active-class="border-blue-500 text-blue-600"
     data-tabs-inactive-class="border-transparent text-gray-500">
```

## Always set `value` on bulk selection checkboxes — `selectedIds` reads from it

```erb
<%# GOOD — checkbox with value for ID collection %>
<input type="checkbox" value="<%= user.id %>"
       data-bulk-selection-target="checkbox"
       data-action="change->bulk-selection#toggle">

<%# BAD — no value means selectedIds returns empty strings %>
<input type="checkbox"
       data-bulk-selection-target="checkbox"
       data-action="change->bulk-selection#toggle">
```

## Wire up complete bulk selection with header checkbox, actions bar, and count

```erb
<div data-controller="bulk-selection">
  <table>
    <thead>
      <tr>
        <th>
          <input type="checkbox"
                 data-bulk-selection-target="selectAll"
                 data-action="change->bulk-selection#toggleAll">
        </th>
        <th>Name</th>
      </tr>
    </thead>
    <tbody>
      <% @users.each do |user| %>
        <tr>
          <td>
            <input type="checkbox" value="<%= user.id %>"
                   data-bulk-selection-target="checkbox"
                   data-action="change->bulk-selection#toggle">
          </td>
          <td><%= user.name %></td>
        </tr>
      <% end %>
    </tbody>
  </table>

  <div data-bulk-selection-target="actionsBar" style="display: none;"
       class="flex items-center gap-4 p-3 bg-blue-50 rounded">
    <span><span data-bulk-selection-target="count">0</span> selected</span>
    <select data-bulk-selection-target="actionSelect"
            data-action="change->bulk-selection#actionChanged">
      <option value="">Choose action...</option>
      <option value="export">Export</option>
    </select>
    <button data-bulk-selection-target="submitButton" disabled
            class="admin-button admin-button--primary admin-button--sm">Apply</button>
  </div>
</div>
```

### Bulk selection targets reference

| Target | Purpose |
|--------|---------|
| `selectAll` | Header checkbox (toggles all) |
| `checkbox` | Individual row checkbox (must have `value`) |
| `actionsBar` | Container shown when items selected |
| `count` | Displays selected count |
| `actionSelect` | Dropdown for bulk action choice |
| `submitButton` | Disabled until items + action selected |

## Integrate bulk selection with slideout panel via shared controller scope

```erb
<div data-controller="bulk-selection slideout-panel"
     data-slideout-panel-url-value="<%= bulk_admin_users_path %>">
  <%# Checkboxes as above... %>
  <div data-bulk-selection-target="actionsBar" style="display: none;">
    <span><span data-bulk-selection-target="count">0</span> selected</span>
    <select data-action="change->slideout-panel#open">
      <option value="">Actions...</option>
      <option value="export">Export</option>
    </select>
  </div>
  <%= render "admin/shared/slideout_panel" %>
</div>
```

The slideout panel reads checked checkboxes via `[data-bulk-selection-target="checkbox"]:checked`.

## Always render breadcrumbs on admin pages below dashboard level

```erb
<%# GOOD — simple (one level) %>
<%= render "admin/shared/breadcrumb", title: "Users" %>
<%# Dashboard > Users %>

<%# GOOD — multi-level %>
<%= render "admin/shared/breadcrumb",
    title: "Edit User",
    links: [{ label: "Users", path: admin_users_path }] %>
<%# Dashboard > Users > Edit User %>

<%# GOOD — three levels %>
<%= render "admin/shared/breadcrumb",
    title: "Subscription Details",
    links: [
      { label: "Accounts", path: admin_accounts_path },
      { label: @account.name, path: admin_account_path(@account) }
    ] %>
<%# Dashboard > Accounts > Acme Corp > Subscription Details %>
```

## Never make the current page a link in breadcrumbs — use `title:` for it

```erb
<%# BAD — current page as a link in the links array %>
<%= render "admin/shared/breadcrumb",
    title: "",
    links: [
      { label: "Users", path: admin_users_path },
      { label: "Edit User", path: edit_admin_user_path(@user) }
    ] %>
```

Dashboard is always auto-included as the first item by the partial.

## Checklist

- [ ] Tab targets and panel targets in matching order
- [ ] Non-default tab panels have `class="hidden"`
- [ ] Tab active/inactive styles use Stimulus classes API
- [ ] Bulk selection checkboxes have `value` attributes
- [ ] Header checkbox wired to `toggleAll`, row checkboxes to `toggle`
- [ ] Actions bar hidden by default, shown when items selected
- [ ] Breadcrumb rendered on all admin pages below dashboard
- [ ] Current page is `title:` param (never a link)
- [ ] Intermediate breadcrumb levels use `links:` array
