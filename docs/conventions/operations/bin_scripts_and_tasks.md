# Bin Scripts and Tasks


## Use `bin/` for shell orchestration, `rake` for Rails-dependent tasks

| Use `bin/` when | Use `rake` when |
|-----------------|-----------------|
| Orchestrating multiple tools (`bin/ci`) | Operating on ActiveRecord models |
| Shell-level ops (DB dumps, SSH, Docker) | Database migrations/seeds |
| No Rails environment needed | Need Rails initializers loaded |
| Interactive setup wizards | Batch data processing |
| Deployment/infrastructure commands | Scheduled background work |

## Always use `set -e` in shell scripts; use `set -euo pipefail` for production scripts

Without `set -e`, failures are silently ignored and subsequent commands run on corrupted state.

```sh
# Bad: no set -e -- "Done!" prints even if migrate fails
#!/usr/bin/env sh
bin/rails db:migrate
bin/rails db:seed
echo "Done!"
```

```sh
# Good: development script
#!/usr/bin/env sh
set -e
bin/rails db:migrate
bin/rails db:seed
echo "Done!"
```

```sh
# Good: production script (stricter)
#!/usr/bin/env bash
set -euo pipefail
```

## Keep wrapper scripts to one line

Scripts like `bin/rubocop` and `bin/brakeman` exist so developers type `bin/rubocop` instead of `bundle exec rubocop`. Keep them minimal.

```sh
# Good: bin/rubocop
#!/usr/bin/env sh
exec bundle exec rubocop "$@"
```

## Label each stage in `bin/ci`

Pipeline order: Brakeman, RuboCop, Herb, RSpec, importmap audit. Each stage gets an `echo "==>"` label. Uses `set -e` to stop at first failure.

## Use `bin/dev` with Overmind, not `rails server`

`bin/dev` checks for Overmind, loads `bin/worktree-env` when present, parses `-p`/`--port`, enables Ruby debug, and runs `overmind start -f Procfile.dev` (web, Tailwind app, Tailwind admin, SolidQueue worker). Check for the dependency before using it:

```sh
if ! command -v overmind >/dev/null 2>&1; then
  echo "Overmind not found. Install: brew install overmind"
  exit 1
fi
exec overmind start -f Procfile.dev
```

## Let `bin/worktree-env` own linked-worktree isolation

In generated PostgreSQL apps, `bin/dev` automatically uses `bin/worktree-env` to allocate an isolated port and database names and to clone development data on first use. Do not hand-configure those values or run a migration merely to initialize a fresh worktree; use `bin/worktree-env --refresh-db` when an existing worktree needs a fresh clone. `bin/agent-rspec` disables cloning while it reads the isolated test database name, and `--sqlite` apps do not ship the harness. See `docs/development/worktrees.md`.

## Use base64 encoding for remote script execution

`bin/prod-exec` and `bin/prod-runner` read Ruby from stdin, base64-encode it, SSH to the server, find the Docker container by label, and pipe the decoded script to `rails runner`. This avoids all shell escaping issues.

```sh
SCRIPT_CONTENT=$(cat)
ENCODED=$(echo "$SCRIPT_CONTENT" | base64)

CONTAINER=$(ssh "$SERVER_USER@$SERVER_HOST" \
  "docker ps --filter label=service=$email_insights \
   --format '{{.Names}}' | head -1")

ssh "$SERVER_USER@$SERVER_HOST" \
  "docker exec $CONTAINER sh -c \
   'echo \"$ENCODED\" | base64 -d | bin/rails runner -'"
```

## Use `ssh -t` and `docker exec -it` for interactive remote commands

`bin/staging-exec` supports subcommands. Interactive commands (`console`, `shell`) need TTY allocation; non-interactive ones (`rake`, `runner`) do not.

```sh
case "$1" in
  console)
    ssh -t "$USER@$HOST" "docker exec -it $CONTAINER bin/rails console"
    ;;
  runner)
    ssh "$USER@$HOST" "docker exec $CONTAINER bin/rails runner $2"
    ;;
esac
```

## Never hardcode server details; use `email_insights` placeholder

Use env vars with required-var syntax (`${VAR:?msg}`) for server details. Use `email_insights` as a placeholder in scripts -- the generator replaces it at generation time. Applies to `bin/backup`, `bin/prod-exec`, `bin/development-db-dump`, etc.

```sh
# Bad
ssh root@192.168.1.100 "docker exec my-app bin/rails console"

# Good
SERVER_HOST="${STAGING_HOST:?Set STAGING_HOST env var}"
SERVER_USER="${STAGING_SSH_USER:-root}"
```

---

## Script categories

| Category | Key scripts |
|----------|------------|
| Development | `bin/dev`, `bin/worktree-env`, `bin/ci`, `bin/rubocop`, `bin/brakeman`, `bin/herb` |
| Setup | `bin/setup_db`, `bin/setup_domain`, `bin/setup_credentials`, `bin/validate_setup` |
| Database | `bin/development-db-dump`, `bin/development-db-sync`, `bin/staging-db-sync` |
| Production | `bin/prod-exec`, `bin/prod-runner`, `bin/staging-exec`, `bin/staging-runner` |
| Docker/Backup | `bin/docker-entrypoint`, `bin/backup` (backup/`--cleanup`/`--list`) |

---

## Checklist

- [ ] Shell scripts start with `set -e`; production scripts use `set -euo pipefail`
- [ ] Linked PostgreSQL worktrees use `bin/worktree-env`; tests suppress development-database cloning
- [ ] Wrapper scripts are one-liners using `exec bundle exec <tool> "$@"`
- [ ] `bin/ci` stages are labeled with `echo` and run in order: lockfile check, Brakeman, Bundler Audit, Gitleaks (skips with a notice when not installed), RuboCop, Herb, solutions lint/index, RSpec, importmap audit
- [ ] Remote execution uses base64 encoding (not inline Ruby in SSH commands)
- [ ] Interactive remote commands use `ssh -t` and `docker exec -it`
- [ ] Server details come from env vars, not hardcoded values
- [ ] Scripts use `email_insights` placeholder for generator replacement
- [ ] `bin/` for shell orchestration; `rake` for Rails-dependent tasks
