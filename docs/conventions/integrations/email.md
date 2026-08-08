# Email


## Inherit all mailers from ApplicationMailer

`ApplicationMailer` sets `from`, `reply_to`, and `layout "mailer"`. Never override the layout.

```ruby
class ApplicationMailer < ActionMailer::Base
  default from: "noreply@emailinsights.com",
          reply_to: "support@emailinsights.com"
  layout "mailer"
end
```

## Follow the one-method-per-email pattern in every mailer

Set instance variables for the template, generate tokens for secure links, call `mail()` with `to:` and `subject:`.

```ruby
# GOOD: simple mailer with token generation
class MagicLinkMailer < ApplicationMailer
  def login_link(user)
    @user = user
    @token = user.generate_token_for(:magic_link)
    @url = magic_login_session_url(token: @token)
    mail to: user.email_address, subject: "Your login link"
  end
end
```

| Mailer | Methods | Purpose |
|--------|---------|---------|
| `MagicLinkMailer` | `login_link(user)` | Passwordless sign-in |
| `RegistrationMailer` | `welcome(user)` | Welcome after signup |
| `PasswordsMailer` | `reset(user)` | Password reset link |
| `PaymentMailer` | `confirmation(payment)`, `refund_confirmation(payment)` | Receipts |

## Always create both `.html.erb` and `.text.erb` for transactional emails

Spam filters penalize HTML-only emails. Every authentication, password, and payment email must have a text variant.

```
# GOOD: both parts exist
app/views/magic_link_mailer/
  login_link.html.erb
  login_link.text.erb
```

```
# BAD: missing text part — spam filter risk
app/views/payment_mailer/
  confirmation.html.erb
  confirmation.text.erb    # MISSING
```

## Use shared mailer partials for consistent branding

All partials live in `app/views/shared/mailer/`:

| Partial | Usage |
|---------|-------|
| `_header` | App name/logo — `<%= render "shared/mailer/header" %>` |
| `_footer` | Copyright + receiving explanation |
| `_button` | CTA with Outlook VML fallback — supports `:primary`, `:secondary`, `:warning` |
| `_info_box` | Colored box — supports `:info`, `:success`, `:warning` |

```erb
<%# GOOD: use shared button partial %>
<%= render "shared/mailer/button", url: @url, text: "Sign In" %>
<%= render "shared/mailer/button", url: @url, text: "Cancel", color: :warning %>
```

```erb
<%# GOOD: info box with block content %>
<%= render layout: "shared/mailer/info_box",
    locals: { type: :success, title: "What's included:" } do %>
  <ul style="margin: 0; padding: 0 0 0 20px;">
    <li style="margin-bottom: 8px;">Feature one</li>
    <li style="margin-bottom: 0;">Feature two</li>
  </ul>
<% end %>
```

## Use table-based HTML markup, never flexbox or grid

`<table role="presentation">` is the only reliable cross-client layout approach.

```erb
<%# BAD: Tailwind/CSS layout classes don't work in email clients %>
<div class="max-w-xl mx-auto p-6 bg-white rounded-lg shadow">
  <h1 class="text-2xl font-bold text-gray-900">Welcome!</h1>
</div>
```

## Use inline `style=""` on shared partials — premailer-rails handles the rest

| Where | CSS approach |
|-------|-------------|
| Layout `<style>` block | Base structural styles — premailer-rails inlines them before delivery |
| Shared partials (`_button`, `_info_box`) | Inline `style=""` attributes directly (cross-client safety) |
| Template content | Use the layout's `<style>` classes; premailer inlines them |

## Embed tokens in URLs, never display them as text

```ruby
# GOOD: token in URL
@url = magic_login_session_url(token: @token)
```

## Use `deliver_later` for all emails from webhook handlers

Ensures emails go out even if the user closes the browser. Use `deliver_now` only for blocking flows like password resets from a form submission.

```ruby
# GOOD: async from webhook
PaymentMailer.confirmation(payment).deliver_later

# BAD: synchronous in controller — blocks the request
PaymentMailer.confirmation(@payment).deliver_now
```

## Development: use letter_opener

Configured in `config/initializers/email.rb`. Visit `http://localhost:3000/letter_opener` for history.

---

## Checklist

- [ ] Mailer inherits from `ApplicationMailer`, uses `layout "mailer"`
- [ ] One method per email, instance variables for template data
- [ ] Both `.html.erb` and `.text.erb` exist for every transactional email
- [ ] Shared partials (`_button`, `_header`, `_footer`, `_info_box`) used for branding
- [ ] HTML uses `<table role="presentation">` layout, no flexbox/grid/Tailwind
- [ ] Shared partials use inline `style=""` attributes
- [ ] Tokens embedded in URLs, not displayed as text
- [ ] Payment/webhook emails use `deliver_later`
- [ ] `_header`, `_footer`, and `PaymentMailer` templates customized per app
