# Pagination


## Use Kaminari with the correct theme — never hand-build pagination

Two Kaminari themes exist with matching partial sets:

| Context | Theme | Partials | Styling |
|---------|-------|----------|---------|
| Application | `"app"` | `kaminari/app/` | Semantic design tokens (`bg-card`, `border-border`, `bg-primary`) |
| Admin | `"admin"` | `kaminari/admin/` | Tailwind palette (`bg-white`, `border-gray-300`, `bg-indigo-600`) |

```erb
<%= paginate @records, theme: "app" %>
<%= paginate @records, theme: "admin" %>
```

## Always pair pagination with `page_entries_info` in a flex row

Count on the left, page links on the right, outside the table card:

```erb
<div class="flex items-center justify-between py-3">
  <div class="text-sm text-gray-500">
    <%= page_entries_info @records, entry_name: "document" %>
  </div>
  <%= paginate @records, theme: "app" %>
</div>
```

This renders: "Displaying documents **1 - 25** of **52** in total" with page links aligned right.

## Always include pagination inside the Turbo Frame

Pagination links must live inside the same `turbo_frame_tag` as the table so that page changes update in-place:

```erb
<%= turbo_frame_tag "documents_list" do %>
  <div class="data-table">
    <%# table content %>
  </div>

  <div class="flex items-center justify-between py-3">
    <div class="text-sm text-gray-500">
      <%= page_entries_info @documents, entry_name: "document" %>
    </div>
    <%= paginate @documents, theme: "app" %>
  </div>
<% end %>
```

All pagination links include `data-turbo-action="advance"` so the browser URL updates when paginating.

## Global config

`config/initializers/kaminari_config.rb`:
- `default_per_page`: 25
- `max_per_page`: 100
- `window`: 2 (pages shown around current page)

Override per-model: `paginates_per 50` in the model class.

## Checklist

- [ ] Using `theme: "app"` or `theme: "admin"` (not bare `paginate`)
- [ ] `page_entries_info` and `paginate` in a flex row (`justify-between`)
- [ ] Pagination row sits inside the Turbo Frame
- [ ] Controller calls `.page(params[:page]).per(N)` on the query
