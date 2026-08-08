---
title: "Environments"
description: "Environment overview — development, preview, staging, production — credentials, storage, queues"
category: operations
applies_to: [environments, development, staging, production, preview, credentials, configuration]
last_updated: 2026-04-01
---

# Environments

## Overview

The application supports four environments. Each has its own database, credentials, and storage configuration.

| Environment | Purpose | Database | Storage | Credentials |
|-------------|---------|----------|---------|-------------|
| **Development** | Local coding | Local PostgreSQL | Local disk | `config/credentials/development.yml.enc` |
| **Preview/PR** | PR testing | Shared staging DB | Staging bucket | `config/credentials/development.yml.enc` |
| **Staging** | Pre-production | Separate staging DB | Staging bucket | `config/credentials/staging.yml.enc` |
| **Production** | Live | Managed production DB | Production bucket | `config/credentials/production.yml.enc` |

## Development

Local development with `bin/dev` (Overmind/Foreman).

- **Database**: Local PostgreSQL (see `config/database.yml`)
- **Storage**: Local disk (`storage/` directory)
- **Background jobs**: SolidQueue with a dedicated `jobs:` process (started by `bin/dev` via Procfile.dev)
- **Email**: letter_opener (opens in browser, no actual sending)
- **Credentials**: `config/credentials/development.yml.enc` or environment variables

### Setup

```bash
bin/setup          # Install deps, create DB, migrate, seed
bin/dev            # Start all processes
```

## Preview / PR Environments

For CI-driven PR preview deployments. Multiple PRs share infrastructure but are isolated at the queue level.

- **Database**: Shared staging database (each PR uses the same schema, different data is acceptable for previews)
- **Storage**: Staging storage bucket
- **Queue isolation**: Active Job `queue_name_prefix` based on PR number to prevent job cross-contamination

### Queue Isolation Pattern

```ruby
# config/environments/staging.rb (used for previews)
config.active_job.queue_name_prefix = ENV["QUEUE_PREFIX"]
config.active_job.queue_name_delimiter = "_"
```

Set `QUEUE_PREFIX=pr-123` for PR #123. Jobs from different PRs are enqueued under a prefixed name (`pr-123_default`) — only a worker that subscribes to the prefixed queue picks them up, keeping PRs isolated.

## Staging

Production-like environment for final testing before production deploys.

- **Database**: Separate staging PostgreSQL (managed, same provider as production)
- **Storage**: Staging storage bucket (separate from production)
- **Background jobs**: SolidQueue with dedicated worker process (`bin/jobs`)
- **Email**: Real delivery to a staging email domain or sandbox
- **Credentials**: `config/credentials/staging.yml.enc`

Staging should mirror production as closely as possible — same Docker image, same Kamal configuration, same infrastructure provider.

## Production

The live environment serving real users.

- **Database**: Managed PostgreSQL (with automated backups, point-in-time recovery)
- **Storage**: Production S3/R2 bucket with CDN
- **Background jobs**: SolidQueue with dedicated worker process(es) (`bin/jobs`, queues from `config/queue.yml`)
- **Email**: Production email provider (Postmark, SES, etc.)
- **Credentials**: `config/credentials/production.yml.enc`
- **Monitoring**: Sentry for errors, PostHog for analytics

### Production Safety

- Never run migrations without a rollback plan
- Use Kamal aliases for single-server commands (see `docs/operations/kamal_patterns.md`)
- Keep production console sessions documented
- Test all changes on staging first

## Credentials Organization

Each environment has its own encrypted credentials file:

```
config/credentials/
  development.yml.enc   # Local development secrets
  development.key        # (gitignored)
  staging.yml.enc       # Staging secrets
  staging.key           # (gitignored)
  production.yml.enc    # Production secrets
  production.key        # (gitignored)
```

Edit credentials:

```bash
bin/rails credentials:edit --environment development
bin/rails credentials:edit --environment staging
bin/rails credentials:edit --environment production
```

### Credential Structure

All environments follow the same structure:

```yaml
secret_key_base: ...

stripe:
  api_key: sk_...
  webhook_secret: whsec_...

storage:
  access_key_id: ...
  secret_access_key: ...
  bucket: ...
  endpoint: ...

sentry:
  dsn: ...

posthog:
  api_key: ...

# ... other service credentials
```

## SolidQueue Queue Isolation

Active Job's `queue_name_prefix` isolates work across environments that share a database:

| Environment | Queue Prefix | Example Queue Name |
|-------------|-------------|-------------------|
| Development | (none) | `default`, `mailers` |
| Preview | `pr-{number}` | `pr-42_default`, `pr-42_mailers` |
| Staging | `staging` (if sharing DB with previews) | `staging_default` |
| Production | (none, separate DB) | `default`, `mailers` |

Staging and production don't need prefixes when they have dedicated databases. Shared-DB environments (preview, staging-with-previews) use a prefix so workers only pick up jobs meant for their deployment.

The prefix lives in `config/initializers/solid_queue.rb` (staging-default) or per-environment config. See `docs/conventions/integrations/solid_queue_patterns.md` for the full pattern.

## Environment-Specific Configuration

Key files that vary by environment:

| File | What Changes |
|------|-------------|
| `config/database.yml` | Database host, name, credentials |
| `config/storage.yml` | Storage service (local vs S3/R2) |
| `config/environments/{env}.rb` | Rails config (caching, email, logging) |
| `config/credentials/{env}.yml.enc` | Encrypted secrets |
| `config/deploy.yml` | Kamal deployment targets |
