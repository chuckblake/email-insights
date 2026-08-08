---
title: "Worktree Development Isolation"
description: "Per-worktree port and database isolation for local development"
category: operations
applies_to: [worktrees, development, bin-dev, database]
last_updated: 2026-08-01
---

# Worktree Development Isolation

Linked git worktrees get their own local Rails port, development database, and
test database. The primary checkout stays unchanged: `bin/dev` defaults to port
`3000`, Rails uses `email_insights_development`, and `bin/worktree-env` emits nothing
and exits successfully.

This harness ships only in generated PostgreSQL apps. Apps generated with
`--sqlite` do not include `bin/worktree-env`.

## Detection

`bin/worktree-env` detects linked worktrees with git metadata:

```bash
git rev-parse --git-dir
git rev-parse --git-common-dir
```

When those values are equal, the checkout is the primary checkout and the script
does nothing. When they differ, the checkout is a linked worktree and the script
uses the current branch name as the worktree identifier. Set `WORKTREE_ID` or
pass an identifier argument to override that value.

## Recorded Environment Contract

Each linked worktree records its resolved values in `.worktree-env` at the repo
root. The file is gitignored and shell-sourceable:

```bash
PORT=3009
DATABASE_URL=postgresql:///email_insights_development_rag_2_example
TEST_DATABASE_NAME=email_insights_test_rag_2_example
WORKTREE_IDENTIFIER=rag-2-example
```

The values are written as shell assignments, with `WORKTREE_IDENTIFIER` using
Bash `%q` quoting so branch-name metacharacters remain safe. Read the recorded
values instead of deriving them again; the file is the contract for `bin/dev`,
`bin/agent-rspec`, and other local tooling.

If a branch is renamed or an assignment becomes stale, delete `.worktree-env`
in that worktree and run `bin/worktree-env` or `bin/dev` again.

## Port Allocation

The resolver hashes the worktree identifier into the reserved local range
`3001`-`3999`, leaving `3000` for the primary checkout. If the candidate port is
already listening, it probes upward through the range until it finds a free port,
then records that value.

Once `.worktree-env` exists, later runs reuse the recorded port. An explicit
`bin/dev -p PORT` or `bin/dev --port PORT` still overrides it for that boot.

## Development Database Isolation

The development database name is derived from the same identifier:

```text
email_insights_development_<sanitized_identifier>
```

The full name is capped to PostgreSQL's 63-character identifier limit. Long
identifiers are truncated and receive a short hash suffix.

The resolver sets `DATABASE_URL`. The development primary, Solid Queue, and
Solid Cable connections inherit that connection, so the app and its local
processes use the worktree database together.

## Development Database Cloning

When a linked worktree allocates its development database for the first time,
`bin/worktree-env` clones the primary `email_insights_development` database into it.
The worktree therefore boots with current development data without a manual
migration or seed step.

The clone runs at **allocation time only**. If the target database already
exists, later runs skip it silently. The database-existence check, rather than
the `.worktree-env` cache alone, makes the operation idempotent and prevents a
clone from overwriting live work.

The primary path uses PostgreSQL's template-copy command:

```bash
createdb -T email_insights_development email_insights_development_<sanitized_identifier>
```

If an active connection prevents the template copy, the harness falls back to
`pg_dump | psql`. A failed fallback drops its partially restored target rather
than leaving a subtly broken database.

Clone failures never fail `bin/dev`. Missing `createdb` or `psql`, a missing
source database, an oversized source, and other clone failures produce warnings
on stderr and leave normal Rails database preparation available. After a
successful clone, copied Solid Queue ready, scheduled, claimed, blocked,
semaphore, and process rows are cleared so the worktree does not replay another
checkout's queued work.

### Re-cloning on demand

```bash
bin/worktree-env --refresh-db
```

This drops only the current worktree's development database and clones it again
from current development data. The recorded port, test database name, and
identifier stay unchanged. The command refuses to drop the configured source
database. If a dev server or console holds a live connection and blocks the
drop, it warns and leaves the existing database unchanged; stop the process and
retry.

### Configuration

| Variable | Default | Purpose |
|----------|---------|---------|
| `WORKTREE_ENV_FILE` | `.worktree-env` | Path used to record and reuse the resolved environment |
| `WORKTREE_PORT_MIN` | `3001` | First port in the worktree allocation range |
| `WORKTREE_PORT_MAX` | `3999` | Last port in the worktree allocation range |
| `WORKTREE_ID` | Current branch or detached commit | Override the worktree identifier |
| `WORKTREE_DB_CLONE` | `1` | Set `0`, `false`, or `no` to disable cloning |
| `WORKTREE_DB_SOURCE` | `email_insights_development` | Development database to clone from |
| `WORKTREE_DB_CLONE_MAX_MB` | `1024` | Skip cloning when the source exceeds this size |
| `WORKTREE_DB_CLONE_TIMEOUT` | `60` | Seconds before a clone command is abandoned |

The size guard always applies. The timeout guard requires `timeout` or
`gtimeout` from GNU coreutils. Neither command ships with stock macOS, so when
neither is installed the clone still runs without a wall-clock timeout.

## Test Database Isolation

The test database is never cloned. A clone would import mutable development data
and make tests depend on local state, so `db:test:prepare` builds each worktree's
test database fresh from the schema.

Linked worktrees record a separate test database base name:

```text
email_insights_test_<sanitized_identifier>
```

`bin/agent-rspec` calls `bin/worktree-env` with `WORKTREE_DB_CLONE=0`, extracts
only `TEST_DATABASE_NAME`, and exports it before preparing or running tests. In
`config/database.yml`, parallel test workers append `TEST_ENV_NUMBER` to that
base name. Running tests therefore never triggers a development database clone.

## Script Integration

`bin/dev` loads `bin/worktree-env` automatically when the harness is present, so
linked worktrees need no manual environment setup. It exports the resolved
`DATABASE_URL` and supplies the recorded port to Overmind; an explicit `-p` or
`--port` remains authoritative.

`bin/agent-rspec` loads the recorded test database name before its main dispatch
and suppresses cloning while it does so. The primary checkout and SQLite apps
continue using their normal port and database behavior.
