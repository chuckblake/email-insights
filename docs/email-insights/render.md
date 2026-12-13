# Email Insights on Render shared

Infrastructure identifier `render-shared`. The [platform Blueprint](https://github.com/chuckblake/render-shared/blob/main/render.yaml)
owns the Ohio web service and shared PostgreSQL 17 instance. The Docker image
includes Chromium and uses one Puma process with an async Solid Queue supervisor.
The single worker serializes captures.
No separate worker, Redis or app cron service is needed.

## Release from Command Center

1. In Command Center, choose **Deploy** for Email Insights and review the
   proposed version and commit. The scheduler tags the reviewed `main` commit
   with an annotated `vMAJOR.MINOR.PATCH` release on GitHub.
2. The [Deploy to Render workflow](../../.github/workflows/deploy-render.yml)
   verifies the latest release tag on `main` and fast-forwards `render-production`
   to that exact commit. Render watches **only** `render-production` with
   Auto-Deploy set to **On Commit**. Keep this branch reserved for the workflow.
   It uses the job's GitHub token and needs no Render credential.
3. Command Center tracks the GitHub job. Check that `email-insights-web` reaches
   **Live** on the same SHA and that `/up` returns 200. For a failed build, retry
   that commit in Render. To ship a fix or revert, merge it into `main` and
   request a new release. Never move a tag or force-push the deployment branch.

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
