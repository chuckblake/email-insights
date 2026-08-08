---
title: "ADR 0001: RSpec over Minitest"
description: "RSpec is the test framework — the conventions corpus, tooling, and 290+ shipped specs are RSpec-shaped"
category: decision
status: accepted
applies_to: [testing, rspec, minitest]
last_updated: 2026-07-19
---

# 0001 — RSpec over Minitest

**Status:** accepted
**Date:** 2026-07-19 (backfilled)

## Context

Rails defaults to Minitest; the template needed one framework for its shipped suite and all agent tooling.

## Decision

RSpec (`rspec-rails`). The entire testing stack is built around it: `docs/conventions/testing/rspec/` conventions, the `bin/agent-rspec` workflow (baseline/post/diff), Cuprite system specs, VCR, SimpleCov, `test-prof`, `parallel_tests`, and the 290+ specs every generated app ships with.

## Alternatives

| Alternative | Why not |
|-------------|---------|
| Minitest | Rails default and faster to boot, but the conventions corpus, agent skills, fixtures idioms, and shipped suite would all need rewriting — and RSpec's matcher/metadata ecosystem is what the agent workflow leans on. |

## Consequences / Invariant

All specs are RSpec; never introduce Minitest tests alongside. Never run `rspec` directly — always `bin/agent-rspec` (see `CLAUDE.md`).

**Revisit when:** effectively never — switching cost grows with every spec.
