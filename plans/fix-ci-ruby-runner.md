---
title: Load models lazily in test Rake tasks
status: implemented
priority: p1
created: 2026-12-12
tags: [ci]
---

PR #20 pinned all four CI jobs to Ubuntu 24.04 and guarded model column checks until the tables exist. The default branch now loads a fresh schema with eager loading enabled. PR #27 retired the Dependabot lockfile repair job, and #22 moved the app to Ruby 3.3.14.

This change lets test Rake tasks such as `db:schema:load` start without loading every application model. The CI test process still loads the application eagerly. The GitHub Actions workflows stay unchanged.

Verify with an empty PostgreSQL database under `CI=true`. Load the schema, confirm the test application eagerly loads with the accounts table available, and run the account and model concern specs.
