---
title: Email System
description: Mailer stack architecture with letter_opener, premailer-rails inline CSS, and delivery patterns
category: application
applies_to: [rails, mailers, email, css]
last_updated: 2026-03-13
---

# Email Conventions

## Stack

| Gem | Purpose |
|-----|---------|
| `letter_opener` | Opens sent emails in the browser during development |
| `premailer-rails` | Automatically inlines CSS into `style=""` attributes before delivery |
| `solid_queue` | Background delivery via `.deliver_later` |

## How Inline CSS Works

Email clients (Gmail, Outlook, Apple Mail) strip `<style>` tags. Our emails survive this because of a two-layer approach:

1. **Layout styles** — `layouts/mailer.html.erb` contains a `<style>` block with base classes (`.container`, `.header`, `.content`, `.footer`, `.btn`). Before delivery, `premailer-rails` automatically converts these into inline `style=""` attributes on each matching HTML element.

2. **Partial styles** — Shared partials (`shared/mailer/_button`, `_header`, `_footer`, `_info_box`) use inline `style=""` attributes directly. This is intentional — partials render in contexts where the layout `<style>` block may not apply, and inline styles are the only guarantee across all email clients.

**You never need to call premailer manually.** It hooks into ActionMailer via a Railtie and processes every outgoing HTML email automatically.

## File Structure

```
app/
├── mailers/
│   ├── application_mailer.rb          # Base class — layout, from/reply-to defaults
│   ├── magic_link_mailer.rb           # login_link(user)
│   ├── passwords_mailer.rb            # reset(user)
│   └── registration_mailer.rb         # welcome(user)
├── views/
│   ├── layouts/
│   │   ├── mailer.html.erb            # HTML wrapper — table layout, <style> block, header/footer partials
│   │   └── mailer.text.erb            # Plain text wrapper
│   ├── shared/mailer/
│   │   ├── _button.html.erb           # CTA button with Outlook VML fallback
│   │   ├── _header.html.erb           # App branding (CUSTOMIZE PER APP)
│   │   ├── _footer.html.erb           # Copyright + legal text
│   │   └── _info_box.html.erb         # Alert/warning/success callout box
│   ├── magic_link_mailer/
│   │   ├── login_link.html.erb        # HTML version
│   │   └── login_link.text.erb        # Plain text version
│   ├── passwords_mailer/
│   │   ├── reset.html.erb
│   │   └── reset.text.erb
│   └── registration_mailer/
│       ├── welcome.html.erb
│       └── welcome.text.erb
```

## Writing a New Mailer

### 1. Create the mailer

```ruby
# app/mailers/invoice_mailer.rb
class InvoiceMailer < ApplicationMailer
  def receipt(user, payment)
    @user = user
    @payment = payment
    mail to: user.email_address, subject: "Your receipt"
  end
end
```

### 2. Create HTML template

```erb
<%# app/views/invoice_mailer/receipt.html.erb %>
<h2>Thanks for your payment, <%= @user.first_name %>!</h2>

<p>We received your payment of <%= number_to_currency(@payment.amount_cents / 100.0) %>.</p>

<%= render "shared/mailer/button", url: root_url, text: "View Account" %>

<%= render layout: "shared/mailer/info_box", locals: { type: :info, title: "Need help?" } do %>
  Reply to this email or contact support@emailinsights.com.
<% end %>
```

### 3. Create text template

```erb
<%# app/views/invoice_mailer/receipt.text.erb %>
Thanks for your payment, <%= @user.first_name %>!
===============================================

We received your payment of <%= number_to_currency(@payment.amount_cents / 100.0) %>.

View your account: <%= root_url %>

Need help? Reply to this email or contact support@emailinsights.com.
```

### 4. Send it

```ruby
InvoiceMailer.receipt(user, payment).deliver_later
```

## Shared Partials

### Button

```erb
<%= render "shared/mailer/button", url: @url, text: "Click Here" %>
<%= render "shared/mailer/button", url: @url, text: "Delete", color: :warning %>
```

Colors: `:primary` (indigo), `:secondary` (dark gray), `:warning` (red).

Includes Outlook VML fallback (`<v:roundrect>`) for bulletproof rendering.

### Info Box

```erb
<%= render layout: "shared/mailer/info_box", locals: { type: :success, title: "Done!" } do %>
  Your account is ready.
<% end %>
```

Types: `:warning` (orange), `:success` (green), `:info` (blue). Title is optional.

### Header / Footer

Rendered by the layout automatically. Customize per app — they use `EmailInsights` and `emailinsights.com` placeholders.

## Rules

- **Always provide both HTML and text versions.** Every `.html.erb` mailer template must have a matching `.text.erb`.
- **Always use `.deliver_later`**, never `.deliver_now`. Emails go through SolidQueue for background delivery.
- **Use shared partials** for buttons, info boxes, headers, footers. Don't duplicate inline HTML.
- **Inline styles in partials.** When writing shared mailer partials, always use `style=""` attributes directly — don't rely on CSS classes.
- **Use table-based layout** for structural elements. `<div>` is fine for text content, but use `<table>` for positioning (email clients ignore flexbox/grid).
- **Test with letter_opener.** In development, sent emails open in a new browser tab automatically. Visit `http://localhost:3000/letter_opener` for history.
- **Keep emails simple.** One CTA button per email. Short copy. No complex layouts.
- **Use placeholders.** `EmailInsights` for app name, `emailinsights.com` for domain references.

## Testing in Development

1. Start the app: `bin/dev`
2. Sign in at `/session/new` — use "Send Login Link" to test magic link email
3. Use "Forgot password?" to test password reset email
4. Register a new account to test welcome email
5. Emails open in the browser via letter_opener
6. Visit `/letter_opener` to see all sent emails

## Previewing Emails (Action Mailer Previews)

Create preview classes in `spec/mailers/previews/` (or `test/mailers/previews/`):

```ruby
# spec/mailers/previews/magic_link_mailer_preview.rb
class MagicLinkMailerPreview < ActionMailer::Preview
  def login_link
    MagicLinkMailer.login_link(User.first)
  end
end
```

Visit `/rails/mailers` in development to see all previews.
