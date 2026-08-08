# frozen_string_literal: true

# Email delivery configuration
#
# letter_opener: Opens emails in the browser during development.
#   Requires explicit delivery_method config (no auto-Railtie).
#   Emails appear at /letter_opener.
#
# premailer-rails: Automatically inlines CSS <style> blocks into
#   style="" attributes on each HTML element before delivery.
#   This ensures emails render consistently across clients (Gmail,
#   Outlook, Apple Mail) that strip <style> tags. Zero config — it
#   hooks into ActionMailer automatically via its Railtie.
#
# How our email CSS works:
#   1. Layout (layouts/mailer.html.erb) has a <style> block with
#      base styles (.container, .header, .content, .footer, .btn)
#   2. Shared partials (shared/mailer/_button, _header, _footer,
#      _info_box) use inline style="" attributes for cross-client safety
#   3. Before delivery, premailer-rails moves the layout's <style>
#      rules into inline attributes on each matching element
#   4. The result: every element carries its own styles, surviving
#      even the most aggressive email client sanitizers
#
# To preview emails in development:
#   - Send any email (e.g., magic link, password reset)
#   - letter_opener pops open a browser tab with the rendered email
#   - Or visit http://localhost:3000/letter_opener for delivery history

Rails.application.configure do
  if Rails.env.development?
    config.action_mailer.delivery_method = :letter_opener
    config.action_mailer.default_url_options = { host: "localhost", port: 3000 }
  end
end
