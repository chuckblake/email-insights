---
title: "Kamal Deployment Patterns"
description: "Kamal aliases, safe command execution, avoiding duplicate DB writes across servers"
category: operations
applies_to: [kamal, deployment, production, server, exec, console, rake]
last_updated: 2026-04-01
---

# Kamal Deployment Patterns

## The Problem: Commands Run on ALL Servers

When you run `kamal app exec`, the command executes on **every server** in your deployment. For a two-server setup, that means:

```bash
# DANGEROUS — runs on ALL servers
kamal app exec "bin/rails runner 'User.create!(email: \"admin@example.com\")'"
# Result: TWO users created, one on each server
```

This is the #1 source of duplicate database writes, double-sent emails, and corrupted data in multi-server deployments.

## The Solution: Kamal Aliases

Define aliases in `config/deploy.yml` that target a single server:

```yaml
# config/deploy.yml
aliases:
  rake: app exec --reuse -p "bin/rails"
  runner: app exec --reuse -p "bin/rails runner"
  console: app exec --reuse -i "bin/rails console"
  shell: app exec --reuse -i "bash"
```

The `--reuse` flag (or `-p` for non-interactive commands) ensures the command runs on **one server only**, reusing an existing container.

### Usage

```bash
# Safe — runs on ONE server
kamal rake db:migrate
kamal runner 'User.count'
kamal console
kamal shell
```

## When `kamal app exec` IS Appropriate

Use `kamal app exec` (without aliases) only for:

- **Read-only operations** across all servers: `kamal app exec 'cat /app/VERSION'`
- **Debugging a specific host**: `kamal app exec --hosts 192.168.1.10 'df -h'`
- **Health checks**: `kamal app exec 'curl -s localhost:3000/up'`

Never use `kamal app exec` for anything that writes to the database, sends emails, enqueues jobs, or modifies external state.

## Quick Reference

| Task | Command | Safe? |
|------|---------|-------|
| Run migration | `kamal rake db:migrate` | Single server |
| Rails console | `kamal console` | Single server |
| Run a script | `kamal runner 'MyService.call'` | Single server |
| Debug shell | `kamal shell` | Single server |
| Seed data | `kamal rake db:seed` | Single server |
| Check disk space | `kamal app exec 'df -h'` | All servers OK (read-only) |
| View logs | `kamal app logs` | Built-in, safe |
| Check version | `kamal app exec 'cat VERSION'` | All servers OK (read-only) |
| Clear cache | `kamal rake tmp:cache:clear` | Single server |
| Restart | `kamal app boot` | Built-in, safe |

## Additional Patterns

### Running Migrations During Deploy

Kamal can run migrations as part of the deploy process. In `deploy.yml`:

```yaml
accessories:
  # ...

traefik:
  # ...

# Hook to run migrations before starting new containers
hooks:
  pre-deploy:
    - bin/rails db:migrate
```

Or run manually before deploying:

```bash
kamal rake db:migrate
kamal deploy
```

### Console Access in Production

```bash
kamal console
```

This drops you into a Rails console on one server. Use for:
- Investigating production data
- Running one-off fixes
- Debugging issues

**Never run destructive operations in production console without a plan.** Document what you're doing and why.

### Accessing Logs

```bash
# Recent logs from all servers
kamal app logs

# Follow logs in real-time
kamal app logs -f

# Logs from a specific host
kamal app logs --hosts 192.168.1.10
```

## Rules

- **Always use aliases** (`kamal rake`, `kamal runner`, `kamal console`) for write operations
- **Never use `kamal app exec` for database writes** — it runs on all servers
- **Test commands on staging first** — especially destructive operations
- **Document production console sessions** — what you ran and why
