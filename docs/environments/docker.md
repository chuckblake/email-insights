---
title: "Docker Development Setup"
description: "Docker Compose development environment — PostgreSQL, Redis, Rails, Tailwind, SolidQueue"
category: operations
applies_to: [docker, containers, docker_compose, development, setup]
last_updated: 2026-04-01
---

# Docker Development Setup

Run the full development stack in Docker containers. Useful for consistent environments across teams, onboarding new developers, and environments where local PostgreSQL/Redis setup is impractical.

## Architecture

```
docker-compose.dev.yml
├── postgres     — PostgreSQL 16, persistent volume
├── redis        — Redis 7, for Action Cable + caching
├── web          — Rails server (Puma)
├── tailwind     — Tailwind CSS watcher
└── worker       — SolidQueue background worker (bin/jobs)
```

All services share a network and can reach each other by service name (e.g., `postgres`, `redis`).

## Files Needed

| File | Purpose |
|------|---------|
| `Dockerfile.dev` | Development Docker image (includes dev dependencies, debugger support) |
| `docker-compose.dev.yml` | Service orchestration |
| `.env` | Environment variables (database URL, Redis URL, etc.) |

### Dockerfile.dev

The development Dockerfile differs from production:
- Includes development and test gems
- Mounts the app directory as a volume (no COPY)
- Runs as non-root user for file permission compatibility
- Includes Node.js for Tailwind CLI

### docker-compose.dev.yml

Key configuration points:
- **Volumes**: App directory mounted for live code reloading
- **Ports**: Rails on 3000, PostgreSQL on 5432 (for direct DB access)
- **Environment**: `DATABASE_URL`, `REDIS_URL`, `RAILS_ENV=development`
- **Depends on**: Web and worker depend on postgres and redis

## Initial Setup

```bash
# 1. Copy environment file
cp .env.example .env
# Edit .env with your credentials

# 2. Add Rails credentials
# (master.key must exist before building)
bin/rails credentials:edit --environment development

# 3. Build images
docker compose -f docker-compose.dev.yml build

# 4. Create and migrate database
docker compose -f docker-compose.dev.yml run web bin/rails db:create db:migrate

# 5. Seed data
docker compose -f docker-compose.dev.yml run web bin/rails db:seed

# 6. Start everything
docker compose -f docker-compose.dev.yml up
```

The app will be available at `http://localhost:3000`.

## Common Commands

| Task | Command |
|------|---------|
| Start all services | `docker compose -f docker-compose.dev.yml up` |
| Start in background | `docker compose -f docker-compose.dev.yml up -d` |
| Stop all services | `docker compose -f docker-compose.dev.yml down` |
| Rails console | `docker compose -f docker-compose.dev.yml exec web bin/rails console` |
| Run migrations | `docker compose -f docker-compose.dev.yml exec web bin/rails db:migrate` |
| Run tests | `docker compose -f docker-compose.dev.yml exec web bin/rspec` |
| Shell access | `docker compose -f docker-compose.dev.yml exec web bash` |
| View logs | `docker compose -f docker-compose.dev.yml logs -f web` |
| Rebuild images | `docker compose -f docker-compose.dev.yml build` |
| Reset database | `docker compose -f docker-compose.dev.yml exec web bin/rails db:reset` |

## Persistent Volumes

Data survives container restarts via named volumes:

```yaml
volumes:
  postgres_data:    # PostgreSQL data directory
  redis_data:       # Redis persistence
  bundle_cache:     # Gem cache (speeds up rebuilds)
  node_modules:     # Node package cache
```

To completely reset (including data):

```bash
docker compose -f docker-compose.dev.yml down -v
```

The `-v` flag removes named volumes. You'll need to re-run setup after this.

## Troubleshooting

### Credentials Error on Boot

```
ActiveSupport::MessageEncryptor::InvalidMessage
```

The Rails master key is missing or wrong. Ensure `config/credentials/development.key` exists and matches the encrypted file. If running in Docker, make sure the key file is mounted or the `RAILS_MASTER_KEY` env var is set.

### Connection Refused (PostgreSQL)

```
PG::ConnectionBad: could not connect to server
```

The database container may not be ready yet. Solutions:
- Add a health check to the postgres service in docker-compose
- Use `depends_on` with `condition: service_healthy`
- Retry: `docker compose -f docker-compose.dev.yml restart web`

### Port Already in Use

```
Bind for 0.0.0.0:3000 failed: port is already allocated
```

Another process is using port 3000. Either stop it or change the port mapping in `docker-compose.dev.yml`:

```yaml
services:
  web:
    ports:
      - "3001:3000"  # Use localhost:3001 instead
```

### Slow File Watching on macOS

Docker Desktop's file system mount can be slow. Mitigations:
- Use `:cached` volume mount mode
- Exclude `node_modules`, `tmp`, `log` from the mount
- Consider using Docker's native file sync (virtiofs) if available

### Gem or Package Changes

After modifying `Gemfile` or `package.json`:

```bash
docker compose -f docker-compose.dev.yml build
docker compose -f docker-compose.dev.yml up
```

### Tailwind Not Rebuilding

If CSS changes aren't reflected, check the tailwind service logs:

```bash
docker compose -f docker-compose.dev.yml logs tailwind
```

Ensure the watcher process is running and watching the correct paths.
