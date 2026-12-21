---
title: Staff view of a received journey email
domain: admin
status: active
last_updated: 2026-12-21
sources:
  - app/views/admin/shared/_sidebar.html.erb
  - app/controllers/admin/journey_reports_controller.rb
  - app/views/admin/journey_reports/index.html.erb
  - app/views/admin/journey_reports/show.html.erb
  - app/controllers/admin/journey_events_controller.rb
  - app/views/admin/journey_events/index.html.erb
  - app/views/admin/journey_events/show.html.erb
  - app/services/journeys/capture.rb
  - config/routes.rb
  - docs/email-insights/publication.md
  - spec/system/admin/journeys_spec.rb
source_hash: 6c4f5b90592f8208
---

# Staff view of a received journey email

## What it is

`GET /admin/journey_profiles/:journey_profile_id/events/:id` shows one stored email to staff: the subject, the receipt time, the full plain text (escaped) and, when `clean_html` is present, the cleaned HTML in a sandboxed iframe. The frame is `tag.iframe(title: "Cleaned email", sandbox: "", srcdoc: Journeys::Capture.document(@event))`. `sandbox=""` turns on every restriction and there is no `src`. The `srcdoc` document starts with a `default-src 'none'` Content-Security-Policy meta tag.

## Why it exists

Staff need to read what a brand sent without opening a mail client. The HTML is sender-controlled and the page sits in a staff admin session that can read across accounts, so containment must not depend on one layer. The ingest scrub, the escaped `srcdoc` attribute, the empty sandbox and the policy tag each cover the others.

## Where it lives

- `app/views/admin/shared/_sidebar.html.erb` links **Journeys** to the report list. The entry stays active for both `journey_reports` and `journey_events`.
- `app/views/admin/journey_reports/index.html.erb` links each brand to its report by ID. Keep pagination in the table frame with `data-turbo-action="advance"` so Back restores the page number. Set `data-turbo-frame="_top"` on the brand link so the report opens as a full page.
- `config/routes.rb` — `resources :journey_profiles, only: []` with a nested `resources :events, only: [:index, :show], controller: "journey_events"` in the admin namespace.
- `Admin::JourneyReportsController#show` finds the report with `find_by` (static 404 page on a miss) and sets `Cache-Control: private, no-store`. It reads all profile events with three grouped queries: `group(:journey_profile_id, :kind).count`, then `minimum` and `maximum` of `occurred_at` over `events.email`. It takes one `Time.current` for the whole request. The view takes counts with `fetch(key, 0)`, so a profile with no events still shows zeros.
- `app/views/admin/journey_reports/show.html.erb` — the only place that displays the eight-character fingerprint (`address_digest.first(8)`). Link the label to the history using the profile ID and keep the fingerprint out of the URL, history and email detail. A profile with zero emails shows "No email yet" once, across the two time columns. The warning appears only when its age is strictly greater than 72 hours. It reads "Issued N days ago, nothing received", where N is whole 24-hour days rounded down (73 hours gives 3 days).
- `app/controllers/admin/journey_events_controller.rb` — inherits `Admin::BaseController` (true-user staff check) and sets `Cache-Control: private, no-store`. The index pages through all `@profile.events` independently of the published edition. Only `show` scopes the lookup through `@profile.events.email`.
- `app/views/admin/journey_events/index.html.erb` — keep full escaped subjects and admin pagination in one Turbo Frame. The paginator uses `data-turbo-action="advance"` so Back restores the page number. Link only email subjects and set `data-turbo-frame="_top"` to open the detail outside the frame.
- `app/views/admin/journey_events/show.html.erb` — admin breadcrumb, header and detail helpers; Turbo `no-cache` through the layout's `:head` slot.
- `app/services/journeys/capture.rb` — `document` is shared with the screenshot job. The page must reuse it unchanged so staff see what the screenshot sees.
- `docs/email-insights/publication.md` — operator description under "Check mail activity".
- `spec/requests/admin/journey_events_spec.rb` — request coverage for the history and email details.

## How to extend it

1. Pass the document to the frame only through `tag.iframe(srcdoc: …)`, which escapes the attribute. Never interpolate email HTML into the page, never use `raw` or `html_safe` on it, and never add `allow-*` tokens to `sandbox`.
2. Look up the profile with `find_by`. For email details, use `find_by` through the profile's `events.email` association. Answer misses with `render file: Rails.public_path.join("404.html"), layout: false, status: :not_found`. This keeps a different profile's event, a non-email event and a missing record on the same 404.
3. Keep the page read-only. New journey data or a new link to this page belongs in its own change with its own Support text (see `CLAUDE.md` rule 7).
4. In request specs, parse the response and the decoded `srcdoc` as two separate documents. Assert the sandbox and policy on the frame, and assert absence of scripts and remote assets in the decoded document.
5. Use two synthetic emails when you test through `Journeys::Inbound.call`: one formatted, one repeating the tracking address. Alias redaction can fall back to plain text and discard formatting (see `data-journey-readable-alias-redaction.md`).

## Common pitfalls

- `find` or `find!` with the usual `RecordNotFound` handling is not enough here. In the test environment (`consider_all_requests_local = true`, `show_exceptions = :rescuable`) the 404 rendered Rails diagnostic HTML, and the response body still contained the other event's subject and body. The suite failed for that reason until the lookup used `find_by` and the static 404 page. The cause was not investigated further, and production behavior was not tested. Treat the diagnostic page as a leak path for any environment that serves local diagnostics.
- A detail link that targets the table frame can show “Content missing” because the detail page has no matching frame. The request specs check the link attributes. `spec/system/admin/journeys_spec.rb` follows **Journeys** to a brand on page two, checks that Back restores that page, then opens the brand, tracking label and email subject to verify the stored message.
- The eight-character fingerprint is 32 bits of a SHA-256 over a space of about 4 million ordered address pairs. Someone who knows the inbound domain can search for the address offline. The page accepts this because it is staff-only, so do not show a fingerprint anywhere else and do not lengthen the display without a decision.
- Test the 72-hour warning with a frozen clock at exactly 72 hours (no warning) and just over it (warning). Compare ages from one request time, not from a second `Time.current` per row.
- `Journeys::Redactor` appends a space to every rendered text node, and Nokogiri keeps it. Compare formatted element text with `strip` and do not compare exact edge whitespace.
- Blank means nil, empty and whitespace only. `clean_html.present?` handles all three. Inbound mail with no HTML normally still has an escaped paragraph, so build a null-HTML example directly with a unique `delivery_digest`.
- Text drawn inside images is not read by the redactor, and the sandbox does not hide it. This page does not remove the need for the reviewer check described in the publication guide.

## See also

- [`data-journey-readable-alias-redaction.md`](data-journey-readable-alias-redaction.md) — what the redactor removes before the page sees the mail.
- [`data-journey-address-reservations.md`](data-journey-address-reservations.md) — why the page never shows an address or digest.
- `docs/email-insights/publication.md` — operator guidance for this page.
