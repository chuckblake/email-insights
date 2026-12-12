# Weekly customer journeys

The homepage and archive are at `/` and `/reports`. The fictional Summit Supply issue works on an empty database. Readers can inspect the cover and counts anonymously. Signing in or registering returns them to the requested report. Member content and image downloads enforce the same access check on the server. The older Monday Experiment remains under the existing staff tools.

The homepage illustrates the fictional Summit Supply report. Published issues appear first in the archive. The homepage signup posts an email address to `/registration/start` and prefills the next registration form once. Completing that form opens the latest published issue, falling back to the sample. Registering from an individual report still returns the reader to that report.

## Start a publication

1. Run `bundle install`, `bin/rails db:prepare` and `bin/dev` using the repo's Ruby and PostgreSQL setup. Use Chrome or Chromium on the worker with its normal browser sandbox enabled. Ferrum can locate an installed Chrome or use its `BROWSER_PATH` environment variable.
2. Configure a dedicated inbound subdomain in [Postmark](https://postmarkapp.com/developer/webhooks/inbound-webhook). Set `JOURNEY_INBOUND_DOMAIN` to that domain. Set `POSTMARK_INBOUND_SECRET` to a strong random secret in both environments. Configure the inbound stream to POST JSON over HTTPS to `/webhooks/postmark` with HTTP Basic username `postmark` and that password. Keep credentials out of logs. Do not use a shared personal mailbox.
3. Configure the template's Anthropic credentials or `ANTHROPIC_API_KEY`. The default model is `claude-sonnet-4-5`. Use `JOURNEY_MODEL` to select another model available to the existing AI client.
4. On [Render](render.md), Puma starts the worker and scheduler. For a separate worker deployment, start `bin/jobs`. The scheduler checks every 15 minutes. A collecting issue with email evidence is queued for analysis on Sunday at 9 a.m. New York time. An approved issue becomes visible Monday at 9 a.m. in that timezone. A later approval publishes on the next check within that week. Empty, failed and unapproved issues stay private. Reserve one issue for each Monday. An issue withdrawn after publication still uses its slot.
5. Keep `JOURNEYS_PAID_ONLY` unset for free registration. Setting it to `true` requires staff status or an existing paid account. Review pricing, customer copy and checkout before enabling it. The MVP does not start subscriptions or send newsletters.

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

Each signup and browsing action is carried out separately by an operator or an authorized agent. Record registration, browse, cart, click, website and gap events with observed copy and accurate times. Avoid personal names in these inputs. A profile name does not establish that an action occurred.

- `generate` queues a new draft. Poll the issue until its state is draft or failed. A failed generation can be retried. Compare each finding against the attached source IDs and check the screenshots before approval. Matching a source ID alone does not establish factual accuracy.
- `render` retries missing email screenshots. A failed Chrome worker or missing frame prevents approval.
- `approve` freezes the reviewed edition for automatic release. A changed event list before approval requires another draft. Messages arriving after approval stay out of the edition. To include new evidence before publication, use `reopen` and generate again.
- `publish` applies the same date and approval rules immediately. The public URL uses the returned slug under `/reports/`.
- `reopen` clears an unpublished draft and preserves evidence. A stuck generation can be reopened after 30 minutes.
- `withdraw` removes the report and images from reader access, and stops new mail collection. It is terminal. Source records remain private in the editorial account.

## Evidence handling and limitations

Postmark receives the original mail. The Rails app uses a digest of the envelope recipient to route each delivery and a digest of the profile and message ID to suppress retries. Unknown recipients are acknowledged and ignored. The recorded time is the first successful webhook receipt, not the sender's clock.

Every issued address stays reserved permanently, across all accounts, so it is never assigned to another profile. The `journey_address_reservations` table holds only the address digest, with no link to a profile, report or account. A reservation survives profile deletion, report deletion and withdrawal. Provisioning also skips a digest held by a live profile without a reservation. The reservation migration reserved the digests of the profiles that existed when it ran. Addresses whose profiles were deleted before then cannot be reconstructed. The migration cannot be rolled back, and a code rollback keeps the table.

The parser keeps scrubbed text and rebuilds a restricted subset of HTML. It removes attachments, recipient fields, tracking links, executable markup, remote assets and message headers. Images may appear as alt text. Screen captures show that cleaned version, with a 12,000-pixel height limit. Original creative fidelity is lower for image-only campaigns. Do not publish a report until a reviewer has checked personal details, coupon codes and every visible claim. Sender-provided prose may still contain identifying information.

The model receives profile labels, observed activity and up to 1,200 characters per event. The application computes the timeline from the snapshot and rejects unknown citations. The editorial API returns all current evidence for review. Do not expose its credentials to reader clients.

## Verification

Run `bin/agent-rspec run spec/models/journey_profile_spec.rb spec/requests/journey_publication_spec.rb spec/services/journeys spec/system/journey_reader_spec.rb`. Before launch, send two test messages to a disposable research profile, retry one delivery, confirm two private captures and inspect the first real model draft. Test a scheduled release and withdrawal before onboarding a brand.
