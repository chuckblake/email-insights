# Weekly customer journeys

The homepage and archive are at `/` and `/reports`. The fictional Summit Supply issue works on an empty database. Readers can inspect the cover and counts anonymously. Signing in returns members to the requested report. Member content and image downloads enforce the same access check on the server. The older Monday Experiment remains under the existing staff tools.

The guest homepage introduces a prospect research pilot for email marketing agencies. The first cohort focuses on Shopify stores. The Summit Supply example uses fictional evidence from the sample report. The Finding, First email and Follow-up controls switch between the observation and two drafts, without sending anything. The archive remains below the example and includes published issues first. Signed-in members keep the weekly report introduction and "Read the latest report" (or "Explore the sample" when nothing is published).

## Beta early access

Public sign-up is closed during the beta (`registrations_open` ships `false` in `config/initializers/registrations.rb`). Registration POSTs and new-user Google or LinkedIn callbacks redirect to sign-in and create nothing; saved users still sign in with a password, a magic link or OAuth. Every former sign-up link (masthead, report gate, sign-in page, site header, `/registration/new`) now reads "Get early access" and points to `/#early-access`.

Signed-out visitors see the agency pilot waitlist on `/` and `/reports`. The existing form posts a work email to `POST /beta_signups`.

- The email is stripped and lowercased, then must match `URI::MailTo::EMAIL_REGEXP` within 254 characters. Personal domains are accepted. Invalid input returns 422 with the form and "Enter a valid work email."; nothing is saved and nothing is truncated.
- A valid email saves one `beta_signups` row (email, a random 24-character token, timestamps) and answers 303 to `/beta_signups/TOKEN/survey`. Repeating the same email, in any case or with spaces, or two simultaneous submissions, returns the first row's URL without changing it. The unique index on `email` decides the winner.
- Every email capture POST counts toward 10 per IP per minute, counted from the first attempt. The eleventh returns 429 with the form and "Too many attempts. Please try again later."
- No user, account or session is created and no email is sent. The lead has no account or creator.

The reusable, nonexpiring token locates a signup. It proves no identity and grants no account or report access. Unknown tokens and numeric row IDs return an empty 404. Because a repeat signup can retrieve the URL, never display a saved email or answer on that page.

1. The survey asks about role, a recent frustration (optional), current workarounds, time spent and the most valuable feature. The seven product choices rotate randomly, including agency prospecting (`prospecting`). None and Other stay last. The existing survey keys and saved answers remain valid.
2. `POST /beta_signups/TOKEN/survey` saves the first complete response. Invalid answers return 422 for correction. After completion, the page asks whether the visitor would join a 20-minute conversation.
3. `POST /beta_signups/TOKEN/conversation` records the first answer. Saving an unchecked box means no. Leaving without saving keeps the question open. Both writes require CSRF protection and redirect back to the survey on success. Once both steps are complete, the page shows only the confirmation.

Staff can open **Beta signups** from Support or visit `/admin/beta_signups` for a read-only list of all leads, newest first. A dash indicates a missing answer. “Not answered” means there is no recorded conversation choice. Only “Yes” indicates interest in a conversation.

## Run a private agency pilot

The waitlist captures interest only. Staff handle research manually. There is no automatic agency onboarding, outreach or storefront access.

1. Agree on ten target stores, the agency's service and any exclusions. Use an isolated private collection. This version uses the weekly report system, which reserves one slot per Monday. Keep private research out of the scheduler's current and upcoming slots. Never approve or publish a pilot.
2. Use one fresh profile per store. Submit the email-only newsletter form once. Record the exact offer, registration time and acknowledgement. Keep form acceptance, email receipt and confirmed subscription separate.
3. Review any double opt-in in the original inbound message in Postmark. Record the result and time. The cleaned copy has no working links. Leave unresolved profiles pending. Stagger signups and check screenshot jobs before adding more on a memory-constrained worker.
4. Over seven days, compare offer wording, terms, timing and destinations from the same shopper's journey. Save relevant event IDs. Check captures for omitted artwork, unique codes, personal details and tracking links. Review the original with an authorized operator before making a claim.
5. For each store, record a pitch, an open question or a reason to skip. Provide evidence, one proposed change, an opener and a follow-up for verified opportunities. A quiet inbox alone proves no defect. Measure which drafts the agency would use, research time saved and whether it requests another batch. Keep sending decisions with the agency.

## Start a publication

1. Run `bundle install`, `bin/rails db:prepare` and `bin/dev` using the repo's Ruby and PostgreSQL setup. Use Chrome or Chromium on the worker with its normal browser sandbox enabled. Ferrum can locate an installed Chrome or use its `BROWSER_PATH` environment variable.
2. Configure a dedicated inbound subdomain in [Postmark](https://postmarkapp.com/developer/webhooks/inbound-webhook). Set `JOURNEY_INBOUND_DOMAIN` to that domain. Set `POSTMARK_INBOUND_SECRET` to a strong random secret in both environments. Configure the inbound stream to POST JSON over HTTPS to `/webhooks/postmark` with HTTP Basic username `postmark` and that password. Keep credentials out of logs. Do not use a shared personal mailbox.
3. Configure the template's Anthropic credentials or `ANTHROPIC_API_KEY`. The default model is `claude-sonnet-4-5`. Use `JOURNEY_MODEL` to select another model available to the existing AI client.
4. On [Render](render.md), Puma starts the worker and scheduler. For a separate worker deployment, start `bin/jobs`. The scheduler checks every 15 minutes. A collecting issue with email evidence is queued for analysis on Sunday at 9 a.m. New York time. An approved issue becomes visible Monday at 9 a.m. in that timezone. A later approval publishes on the next check within that week. Empty, failed and unapproved issues stay private. Reserve one issue for each Monday. An issue withdrawn after publication still uses its slot.
5. Keep `JOURNEYS_PAID_ONLY` unset so every signed-in member can read issues. Setting it to `true` requires staff status or an existing paid account. Review pricing, customer copy and checkout before enabling it. The MVP does not start subscriptions or send newsletters.

## Check mail activity

Staff can select **Journeys** in the admin sidebar or open `/admin/journey_reports` from Support. The read-only list includes reports across all accounts and statuses, including withdrawn reports. It shows 20 reports per page, newest activity first. Activity is the latest email receipt time or, if no mail has arrived, the report creation time.

The totals cover all pages and count reports, attached tracking profiles and emails received in the last 168 hours. Each row shows the brand, account, tracking address count, all-time email count, newest email time and report creation date. Dates and times use UTC. The list never displays tracking addresses.

Select a brand to open its report. Use Back to return to the same page of the list. You can also open `/admin/journey_reports/:id` with the report ID.

The report shows one row per tracking profile in ascending profile ID order. Each row shows when the address was issued, how many emails arrived, the first and newest receipt times and counts for each type of observation. If an address goes more than 72 hours without mail, a warning beside “No email yet” shows the number of full 24-hour days since it was issued. Other activity does not clear the warning.

Select a tracking label to see its event history, or use the profile ID from the staff journey API to open `/admin/journey_profiles/:journey_profile_id/events`. The history lists all stored events for that profile, including events outside the published edition. It shows 20 events per page, newest first, with the UTC time, kind and full scrubbed subject.

Select an email subject to read the message. Use Back to return to the same page of events. You can also open `/admin/journey_profiles/:journey_profile_id/events/:id` with the profile and event IDs from the API.

The report, event history and email detail pages require signed-in staff and work across accounts and report statuses, including withdrawn reports. Guests and non-staff users get a redirect to `/` with "Not authorized." and no mail data. A missing report or profile returns 404. Email details also return 404 for a missing event, an event that belongs to another profile or an event that is not an email.

All three pages are read-only and send `Cache-Control: private, no-store` and Turbo `no-cache`. Only the report page shows a fingerprint, the first eight characters of the address digest. Keep it private. The event history and email details show neither the tracking address nor any part of its digest.

The email detail page shows the scrubbed subject, the receipt time in UTC (ISO 8601 with seconds, ending in `Z`) and the complete stored plain text, escaped. When the email has cleaned HTML, the page shows it in one iframe titled "Cleaned email". The frame has an empty `sandbox` attribute, no `src` and a `srcdoc` built by `Journeys::Capture.document`. That document starts with a Content-Security-Policy of `default-src 'none'; style-src 'unsafe-inline'`, the same one the screenshot uses. Scripts and remote images were removed when the mail arrived, and the frame cannot run script or load remote assets. Mail with no HTML, or only blank HTML, shows no frame.

The page can only show what ingest stored. When a visible readable tracking address appears in the message, the redactor can fall back to plain text, so the frame may lose formatting. Text drawn inside images is not checked.

## Operate with an agent

Use a dedicated staff user in the editorial account. Issue its revocable API key in Settings → API Key. Give agents the OpenAPI document from `/api/v1/openapi`. Send `Authorization: Bearer <key>` and JSON. A normal member key cannot administer issues. A staff key can affect only its own account's issues. Published editions are visible across accounts.

| Method | Path under /api/v1 | Request or result |
| --- | --- | --- |
| GET | /journeys | List release dates and states |
| POST | /journeys | Supply `brand` and Monday `week_of` as YYYY-MM-DD |
| GET | /journeys/:id | Inspect the profiles, scrubbed event list, private screenshot paths and edition |
| POST | /journeys/:id/profile | Supply a public `label`. Save the one-time address in restricted agent storage. A 409 `Could not allocate a tracking address. Try again.` means 100 drawn addresses were taken; repeat the request |
| POST | /journeys/:id/event | Supply `profile_id`, `kind`, `subject`, `occurred_at` with time zone, and optional `body` |
| GET | /journeys/:id/image/:event_id | Download a private JPEG for editorial review |
| PATCH | /journeys/:id | Change `week_of` or supply a complete corrected draft `edition` with title, intro and findings |
| POST | /journeys/:id/transition | Supply one `operation` from the list below |

Sample sequence using fictional input. Replace the example Monday and IDs with your current schedule and returned IDs.

```sh
export BASE_URL='https://your-host.example/api/v1'
# Supply JOURNEY_KEY through your secret manager.
journey_request() {
  curl --fail-with-body --silent --show-error \
    -H "Authorization: Bearer $JOURNEY_KEY" -H 'Content-Type: application/json' \
    "$BASE_URL/$1" "${@:2}"
}
journey_request journeys -d '{"brand":"Example Outdoors","week_of":"2027-01-11"}'
journey_request journeys/1/profile -d '{"label":"Cart abandoner"}'
journey_request journeys/1/event -d '{"profile_id":1,"kind":"cart","subject":"Added one backpack","occurred_at":"2027-01-04T12:00:00-05:00"}'
journey_request journeys/1
journey_request journeys/1/transition -d '{"operation":"generate"}'
```

The profile request returns the tracking address once, in a `private, no-store` response. Later responses and request logs never contain it, and a lost or slow response cannot be recovered: provision a new profile instead. Save the address in restricted operator or agent storage. Use one profile and its address for exactly one website signup and for all of that signup's follow-up mail; provision another profile for another signup. Repeating a label on the same issue returns 422 and creates nothing. The address only routes mail to the profile. It is never authentication, so do not use it as a password or a proof of identity.

Each signup and browsing action is carried out separately by an operator or an authorized agent. Record registration, browse, cart, click, website and gap events with observed copy and accurate times. Avoid personal names in these inputs. A profile name does not establish that an action occurred.

- `generate` queues a new draft. Poll the issue until its state is draft or failed. A failed generation can be retried. Compare each finding against the attached source IDs and check the screenshots before approval. Matching a source ID alone does not establish factual accuracy.
- `render` retries missing email screenshots. A failed Chrome worker or missing frame prevents approval.
- `approve` freezes the reviewed edition for automatic release. A changed event list before approval requires another draft. Messages arriving after approval stay out of the edition. To include new evidence before publication, use `reopen` and generate again.
- `publish` applies the same date and approval rules immediately. The public URL uses the returned slug under `/reports/`.
- `reopen` clears an unpublished draft and preserves evidence. A stuck generation can be reopened after 30 minutes.
- `withdraw` permanently ends reader access to the report and images and stops new mail collection. Readers cannot access the retained source records. The staff API remains scoped to the editorial account. Staff can still see the withdrawn report's mail activity in the read-only admin list across accounts, and can open its received emails at their admin detail URLs.

## Evidence handling and limitations

Postmark receives the original mail. The Rails app uses a digest of the envelope recipient to route each delivery and a digest of the profile and message ID to suppress retries. Unknown recipients are acknowledged and ignored. The recorded time is the first successful webhook receipt, not the sender's clock.

Every issued address stays reserved permanently, across all accounts, so it is never assigned to another profile. The `journey_address_reservations` table holds only the address digest, with no link to a profile, report or account. A reservation survives profile deletion, report deletion and withdrawal. Provisioning also skips a digest held by a live profile without a reservation. The reservation migration reserved the digests of the profiles that existed when it ran. Addresses whose profiles were deleted before then cannot be reconstructed. The migration cannot be rolled back, and a code rollback keeps the table.

The parser keeps scrubbed text and rebuilds a restricted subset of HTML. It removes attachments, recipient fields, tracking links, executable markup, remote assets and message headers. Images may appear as alt text. Screen captures show that cleaned version, with a 12,000-pixel height limit. Original creative fidelity is lower for image-only campaigns. Do not publish a report until a reviewer has checked personal details, coupon codes and every visible claim. Sender-provided prose may still contain identifying information.

Provisioning issues readable addresses: two different words from the 2,000-word list in `app/services/journeys/address_words.rb`, joined by one hyphen, at the inbound domain (`maple-lantern@your-inbound-domain`). The words are drawn at random, without the brand, account, report or label, and their order matters, so there are 3,998,000 pairs. No counter or identifier is added. Older hexadecimal `ei-` addresses still route. Any such pair counts as a tracking address, whether or not a profile uses it:

- Evidence: email subjects, bodies and cleaned HTML, and observation subjects and bodies, show `[redacted]` in place of the pair, with or without its domain. Upper case, percent and HTML entity encodings, text split by tags (`ma<b>ple</b>-la<span>ntern</span>`) and encodings split by tags or spaces (`maple%<b> 2D</b>lantern`) are decoded and joined before the check. Tags are removed both as a browser reads them, so a quoted attribute or a comment may hold `>` (`ma<b title='>'>ple</b>-lantern`), and from each `<` to the next `>`. The text is also read as the HTML parser builds the page, so text that the parser moves is checked in the order a browser shows it: stray text inside a table goes before the table (`<table><tr><td>-lantern</td></tr>maple</table>` reads `maple-lantern`).
- Public copy: a label, brand or draft title, intro, finding heading or finding text that holds a pair returns 422 `Check the issue date, public labels, evidence and required fields.` and saves nothing. A rejected edit keeps the previous draft. Generated copy with a pair fails the generation. Retry `generate`; edit only a successful draft.
- False positives: an ordinary compound of two list words (`pine-cone`), or two list words around a spaced hyphen (`garden - lantern`), is treated as an alias. Reword it or write it with a space. The list leaves out words that often form compounds in marketing copy.
- Kept: a letter, digit, underscore or hyphen next to the pair makes another word, so `maple-lantern-extra`, `1maple-lantern` and `_maple-lantern` stay readable, as does a repeated word (`maple-maple`). Full email addresses are still redacted.
- The cleaned HTML must show its text in the order that was checked. If the rebuilt HTML moves text when a browser reads it (a table caption, rebuilt as plain inline markup, goes before its table), the email falls back to plain text.
- An email that holds a pair falls back to plain text. The rest of its text, nonmatches included, keeps its spacing. In an email, an inline tag between a digit and the pair keeps the nonmatch, as the reader sees it. In a subject or observation, a literal tag is a word boundary.
- Whitespace inside a word does not hide a pair split into at most six pieces (`ma ple-lantern 15% off`). A pair split into more pieces is found only when its whitespace-free form keeps a word boundary, and then that field loses its spacing.
- Hexadecimal addresses get the same decoding: an encoding split by tags or spaces (`ei-01234567%<b> 38</b>9abc…`) is joined before the check, and the surrounding text keeps its spacing. Whitespace is removed again after each decode until the text is stable, so a decode that adds a space (`% 25% 2038`, or `maple% 25% 202Dlantern` for a pair) does not hide the address. Readable pairs keep the spacing of the surrounding text in the same way.
- HTML character references are decoded as a browser decodes them in text, including HTML5 names (`maple-&NewLine;lantern`) and references without a semicolon (`maple&#45lantern`).
- Message bodies and alt text are shortened only at whitespace. The renderer puts a space between inline elements, so a cut can still end in a pair once whitespace is removed (`.maple-lantern -extra`); the cut then drops words until it does not. Every length limit uses this cut, with no ellipsis unless stated: email subjects (250 characters) and observation bodies (5,000 characters) after redaction, the report preview (260 characters) and the model's evidence excerpt (1,200 characters). A subject with no word that fits becomes `Untitled email`.
- The report preview of a body longer than 260 characters is cut at 257 characters and ends in `...`, so it may end early or show only `...`. The email dialog still shows the full stored text.
- Screenshots show the cleaned document only. Text drawn inside images is not read, so the reviewer check stays required.

Request logs filter `label`, `brand` and the whole `edition`, as well as the Postmark fields, `subject` and `body`. The filter applies to parameters with these names in every controller.

The model receives profile labels, observed activity and up to 1,200 characters per event, cut at a safe word as above; an event with no word that fits keeps its row with empty text. The application computes the timeline from the snapshot and rejects unknown citations. The editorial API returns all current evidence for review. Do not expose its credentials to reader clients.

## Verification

Run `bin/agent-rspec run spec/models/journey_profile_spec.rb spec/requests/journey_publication_spec.rb spec/services/journeys spec/system/journey_reader_spec.rb`. Before launch, send two test messages to a disposable research profile, retry one delivery, confirm two private captures and inspect the first real model draft. Test a scheduled release and withdrawal before onboarding a brand.
