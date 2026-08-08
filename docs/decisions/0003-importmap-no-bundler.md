---
title: "ADR 0003: Importmap, no JS bundler"
description: "No Node build step — importmap + Stimulus, gem-served JS, third-party packages vendored at generation"
category: decision
status: accepted
applies_to: [javascript, importmap, stimulus, bundler, esbuild]
last_updated: 2026-07-19
---

# 0003 — Importmap, no JS bundler

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

The frontend needed a JS strategy that stays maintainable with no dedicated frontend build infrastructure and works for agent-driven development.

## Decision

`importmap-rails` with Stimulus controllers; no bundler, no `node_modules` at runtime. Gem-provided JS (turbo, stimulus, activestorage, lexxy) is served from gem asset paths; third-party npm packages are vendored once at generation time via `bin/importmap pin`. Tailwind runs via `tailwindcss-rails` (standalone binary), not a Node toolchain.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| esbuild/vite + jsbundling | Adds a Node build step, watch process, and dependency churn to every app; nothing in the kernel needs JSX/TS. |
| Webpacker-era setups | Deprecated; maintenance sink. |

## Consequences / Invariant

No pattern may introduce a build-step dependency (no JSX, no TypeScript, no npm-installed runtime deps). New JS is plain Stimulus controllers; new third-party libs must be importmap-pinnable. This decision also drives ADR 0005 (admin gems bring their own asset pipelines).

**Revisit when:** a feature genuinely requires a compiled frontend (rich editor beyond Lexxy, canvas-heavy UI) — and then prefer an isolated island over converting the app.
