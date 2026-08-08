# Micro Interactions


## Clipboard: use `clipboard_controller` with `source` target and `copy` action

Extends `@stimulus-components/clipboard`. Set success feedback text and duration.

```erb
<%# GOOD %>
<div data-controller="clipboard">
  <input type="text" value="https://example.com/invite/abc123"
         data-clipboard-target="source" readonly class="form-input">
  <button data-action="clipboard#copy"
          data-clipboard-success-content="Copied!"
          class="admin-button admin-button--secondary admin-button--sm">
    Copy Link
  </button>
</div>
```

**Values:** `successContent` (default `"Copied!"`), `successDuration` (default `2000`ms).

## Character count: always wire `input->char-count#update` on the text field

Without the `input` action, the count only updates on connect (page load).

```erb
<%# GOOD %>
<div data-controller="char-count" data-char-count-max-value="280">
  <textarea data-char-count-target="input"
            data-action="input->char-count#update"
            class="form-textarea" rows="3"></textarea>
  <p class="text-sm mt-1">
    <span data-char-count-target="count" class="text-gray-400">0</span>/280
  </p>
</div>

<%# BAD — missing input action, count stays at 0 %>
<div data-controller="char-count" data-char-count-max-value="280">
  <textarea data-char-count-target="input"></textarea>
  <span data-char-count-target="count">0</span>/280
</div>
```

**Targets:** `input`, `count`. **Values:** `max` (Number, optional). Counter turns `text-red-500` when exceeded.

## Form reset: use `field` targets to clear specific inputs — never reset the whole form

The `form-reset` controller clears only targeted fields after successful Turbo submission. A full form reset would clear hidden fields (CSRF token, etc.).

```erb
<%# GOOD — targeted field reset %>
<%= form_with url: messages_path,
    data: {
      controller: "form-reset",
      action: "turbo:submit-end->form-reset#reset"
    } do |f| %>
  <%= f.text_area :message,
      data: { form_reset_target: "field" },
      placeholder: "Type a message..." %>
  <%= f.submit "Send", class: "admin-button admin-button--primary" %>
<% end %>

<%# BAD — resetAll would clear hidden fields too %>
<%= form_with url: path,
    data: { action: "turbo:submit-end->form-reset#resetAll" } do |f| %>
```

## Escape redirect: never use on pages that also have modals

The `escape-redirect` controller navigates to a URL on Escape. It conflicts with modal escape-to-close.

```erb
<%# GOOD — edit page with Escape back to list %>
<div data-controller="escape-redirect"
     data-escape-redirect-url-value="<%= admin_users_path %>">
  <%# edit form content %>
</div>

<%# BAD — conflicts with modal escape-to-close %>
<div data-controller="escape-redirect" data-escape-redirect-url-value="/admin">
  <div data-controller="modal">...</div>
</div>
```

## Scroll bottom: attach to the scrollable container — no configuration needed

Auto-scrolls on connect and whenever child content changes (uses MutationObserver).

```erb
<div data-controller="scroll-bottom" class="h-96 overflow-y-auto">
  <div id="messages"><%= render @messages %></div>
</div>
```

## Lightbox: use `data-index` on each slide target

Supports keyboard navigation (Escape, ArrowLeft, ArrowRight), backdrop click to close, and View Transitions API when available.

```erb
<div data-controller="lightbox" class="grid grid-cols-3 gap-4">
  <% @images.each_with_index do |image, i| %>
    <div data-lightbox-target="slide"
         data-action="click->lightbox#open"
         data-index="<%= i %>"
         class="cursor-pointer">
      <%= image_tag image.url, class: "rounded-lg" %>
    </div>
  <% end %>
</div>
```

## Signin toggle: switch between magic link and password forms

Transfers email value between forms and focuses the email field on switch.

```erb
<div data-controller="signin-toggle">
  <div data-signin-toggle-target="magicLink">
    <%= form_with url: magic_links_path do |f| %>
      <%= f.email_field :email_address, placeholder: "Email" %>
      <%= f.submit "Send Magic Link" %>
    <% end %>
    <button data-action="click->signin-toggle#showPassword">Use password instead</button>
  </div>
  <div data-signin-toggle-target="password" class="hidden">
    <%= form_with url: session_path do |f| %>
      <%= f.email_field :email_address, placeholder: "Email" %>
      <%= f.password_field :password, placeholder: "Password" %>
      <%= f.submit "Sign In" %>
    <% end %>
    <button data-action="click->signin-toggle#showMagicLink">Use magic link instead</button>
  </div>
</div>
```

## Mobile menu: toggle hamburger/X icons and overlay

```erb
<div data-controller="mobile-menu">
  <button data-action="click->mobile-menu#toggle">
    <span data-mobile-menu-target="hamburger"><%# hamburger SVG %></span>
    <span data-mobile-menu-target="close" class="hidden"><%# X SVG %></span>
  </button>
  <div data-mobile-menu-target="overlay" class="hidden fixed inset-0 bg-black/50 z-30"></div>
  <nav data-mobile-menu-target="menu" class="hidden fixed inset-y-0 left-0 w-64 bg-white z-40">
    <%# nav links %>
  </nav>
</div>
```

**Targets:** `menu`, `hamburger`, `close`, `overlay`. Registers Escape key listener on open.

## Dev tools: activate all panel outlets

Admin-only utility. Wire panel outlets and call `activateAll`.

```erb
<body data-controller="dev-tools" data-dev-tools-panel-outlet="[data-controller='panel']">
  <button data-action="dev-tools#activateAll" class="admin-button admin-button--sm">
    Enable Dev Panels
  </button>
</body>
```

## Quick reference table

| Controller | Key targets | Key action | Gotcha |
|------------|------------|------------|--------|
| `clipboard` | `source` | `copy` | Extends stimulus-components library |
| `char-count` | `input`, `count` | `update` (on `input` event) | Must wire `input` action or count stays at 0 |
| `form-reset` | `field` | `reset` (on `turbo:submit-end`) | Only clears `field` targets, not whole form |
| `escape-redirect` | — | auto (keydown) | Conflicts with modal Escape |
| `scroll-bottom` | — | auto (MutationObserver) | Attach to scrollable container |
| `lightbox` | `slide` | `open` | Each slide needs `data-index` |
| `signin-toggle` | `magicLink`, `password` | `showPassword`, `showMagicLink` | Transfers email between forms |
| `mobile-menu` | `menu`, `hamburger`, `close`, `overlay` | `toggle` | Registers Escape listener |
| `dev-tools` | — (uses outlets) | `activateAll` | Admin-only |

## Checklist

- [ ] Clipboard has `source` target on input and `copy` action on button
- [ ] Character count has `input->char-count#update` wired on the text field
- [ ] Form reset uses `field` targets (not whole-form reset)
- [ ] Escape redirect not used on pages with modals
- [ ] Lightbox slides have sequential `data-index` attributes
- [ ] Mobile menu has all four targets (`menu`, `hamburger`, `close`, `overlay`)
- [ ] Signin toggle starts with password form `hidden`
