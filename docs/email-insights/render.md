# Email Insights on Render shared

Infrastructure identifier `render-shared`. The [platform Blueprint](https://github.com/chuckblake/render-shared/blob/main/render.yaml)
owns the Ohio web service and shared PostgreSQL 17 instance. Deploy from this
repo's main branch. The Docker image includes Chromium and uses one Puma
process with an async Solid Queue supervisor. The single worker serializes captures.
No separate worker, Redis or app cron service is needed.

## Configuration

- Use the platform provisioning script for the isolated database and login.
  Set `DATABASE_URL` to its internal transaction pool and `DIRECT_DATABASE_URL`
  to its direct connection. Never give the web service the platform login.
  Preinstall vector as the platform administrator. Run `bin/prepare-production`
  before each release. All four Rails connections use the same schema.
- Keep a stable random `SECRET_KEY_BASE` in Render for a fresh deployment.
  To use encrypted credentials set `RAILS_MASTER_KEY` to their matching key.
  Configure SMTP for welcome mail and password resets, and Cloudflare R2 for template
  uploads. The journey screenshots live in PostgreSQL.
- Set `ANTHROPIC_API_KEY` or encrypted Anthropic credentials and a dedicated
  `JOURNEY_INBOUND_DOMAIN` before enabling collection. Configure the generated
  `POSTMARK_INBOUND_SECRET` as the password for Postmark's HTTP Basic username
  `postmark`. See [publication setup](publication.md). Keep `JOURNEYS_PAID_ONLY`
  unset. Set `APP_HOST` only when switching to a custom hostname.

## Verify and recover

Check `/up`, `/`, `/reports/summit-supply`, registration, email delivery and
private screenshot access. Verify the worker, dispatcher and scheduler in `/jobs`.
Test duplicate delivery and two scrubbed captures while measuring memory and
request latency. Keep ingestion off if the Chromium sandbox or 512 MB budget fails.
Scale this web service independently if needed. Check backup freshness before
migrations. Roll back code only against a compatible schema, or restore the app
into a new database and switch both URLs together.
