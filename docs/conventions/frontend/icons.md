# Icons


## Use the `icon()` dispatcher — never render icons directly

`icon()` is a single entry point that delegates to the correct renderer based on the current theme. Call it the same way everywhere; the controller determines which icon set renders.

```erb
<%# Works in both app and admin views %>
<%= icon(:search) %>
<%= icon(:edit, size: "w-4 h-4") %>
<%= icon(:delete, css_class: "text-red-600") %>
```

## Two icon sets, one dispatcher

| Theme | Set by | Helper | Renders as |
|-------|--------|--------|------------|
| `:svg` (default) | `ApplicationController` | `IconsHelper` | Inline `<svg>` elements (Heroicon-style) |
| `:tabler` | `set_icon_theme :tabler` in controller | `Admin::IconsHelper` | `<span>` with Tabler icon font class |

The `Themeable` concern provides `set_icon_theme`:

```ruby
class Admin::BaseController < ApplicationController
  set_icon_theme :tabler
end
```

App controllers don't need to set anything — `:svg` is the default.

## Adding new icons

**App-level (SVG):** Add the SVG path data to `IconsHelper::SVGS`:

```ruby
SVGS = {
  my_icon: <<~SVG.strip,
    <path stroke-linecap="round" stroke-linejoin="round" d="M..."/>
  SVG
}
```

**Admin-level (Tabler):** Add the Tabler class name to `Admin::IconsHelper::TABLER_ICONS`:

```ruby
TABLER_ICONS = {
  my_icon: "tabler-my-icon-outline",
}
```

## Prefer `icon()` over legacy wrappers

`svg_icon()` and `admin_icon()` are backward-compat wrappers. Use `icon()` for all new code — it automatically picks the right renderer.

## Checklist

- [ ] Using `icon(:name)` — not `svg_icon` or `admin_icon`
- [ ] New SVG icons added to `IconsHelper::SVGS`
- [ ] New admin icons added to `Admin::IconsHelper::TABLER_ICONS`
- [ ] Controller sets `set_icon_theme :tabler` if using Tabler icons
