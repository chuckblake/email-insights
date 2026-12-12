# Deploy Email Insights on Render

The [Blueprint](../../render.yaml) defines a single Docker web service and a private PostgreSQL 17 database in Ohio. The web service has 1 CPU and 2 GB of RAM for Rails and Chromium. PostgreSQL starts with 256 MB of RAM and 1 GB of storage. Monitor growth as screenshots accumulate. Both use paid plans. Review the estimated invoice in Render before approving creation. Automatic deploys are off. This configuration reads `main`. Merge the reviewed changes there before the first sync.

## Before the first deploy

1. Connect the GitHub repo to Render. Select **New → Blueprint**, pick the repository and review the service names and plans. Reuse or reconcile existing services before creating new ones.
2. Supply the Rails master key for `config/credentials.yml.enc` as `RAILS_MASTER_KEY` through Render's secret settings. Keep every key out of Git, build arguments, logs and chat. Confirm that the encrypted credentials contain working SMTP settings for outbound mail and the Cloudflare R2 settings used by the template's uploads. Journey screenshots live in PostgreSQL.
3. Supply `ANTHROPIC_API_KEY` and the dedicated `JOURNEY_INBOUND_DOMAIN`. The encrypted Anthropic credential takes precedence if present. Check `JOURNEY_MODEL` against the enabled models in this account. Keep `JOURNEYS_PAID_ONLY` unset.
4. Render supplies `DATABASE_URL` and generates `POSTMARK_INBOUND_SECRET`. After deploy, use that secret as the HTTP Basic password for the Postmark inbound webhook with username `postmark`. Follow the [publication guide](publication.md) to set up the domain, editorial account and agent. Set `APP_HOST` to a bare hostname when using a custom domain. Otherwise mail links use the service hostname.

## Verify the release

- The pre-deploy command runs `bin/rails db:prepare` against the primary connection. The same database contains pgvector, sessions, the Solid Queue tables, Solid Cache and Solid Cable. Verify the database user can enable the vector extension. Sample users and CMS data are development/test only.
- Check `/up`, `/`, and `/reports/summit-supply`. Register with a controlled mailbox, confirm the email link host and verify that signed-out requests cannot fetch member screenshots.
- Puma runs a single asynchronous Solid Queue supervisor and worker. Confirm the worker, dispatcher and recurring scheduler in `/jobs` using a staff account. Avoid starting a second `bin/jobs` process on this configuration.
- Test a disposable journey with two inbound messages and one duplicate delivery. Verify the two scrubbed screenshots, the draft, and the approval gate before accepting real traffic. The image includes Chromium with its sandbox. If the host cannot start it, move capture to a compatible worker before enabling collection.
- Check memory, request latency and queue delay during capture. If jobs need their own service, remove `SOLID_QUEUE_IN_PUMA` from web and start one worker with `bin/jobs`, the same image, shared database, queue configuration and secrets.
- Before a later manual deploy, review database migrations and backups. A service rollback alone leaves the database schema in place.
