---
title: Deploy Email Insights on Render shared
status: in-progress
priority: p1
created: 2026-12-12
effort: large
tags: [infrastructure, render, production]
---

Start with one Ohio Docker web service and one private shared PostgreSQL instance.
Use the platform repository as the service registry. Keep app-specific logins
and data isolated. The existing standalone Blueprint is superseded on cutover.

- Test the shared role against a second database and prove both directions of isolation.
- Prepare the schema on the direct connection with vector installed. Use transaction
  pooling for web, queue, cache and cable. Smoke test a scheduled job and broadcast.
- Verify the release on the Render hostname, including the public report, signup,
  and protected screenshots. Check Chromium memory before enabling ingestion.
- Back up to private object storage and restore into a fresh database before onboarding
  production data from another app. Never replay restored jobs automatically.

If launch fails, disable ingress for inbound mail, keep the database intact, and
redeploy the previous compatible release. Stop expansion until recovery is verified.
