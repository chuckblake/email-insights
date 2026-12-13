---
title: Upgrade RubyLLM and preserve chat history (EMA-1)
status: implemented
priority: p1
created: 2026-12-13
tags: [ai, migrations, security]
---

## Goal

Upgrade RubyLLM to 2.x, preserve existing conversations, and remove the accepted advisory exceptions.

## Plan

1. Compare the generated records, associations and client API with Community Bot.
2. Migrate data with an idempotent upgrade. Verify a populated database and an empty install.
3. Exercise boot, audit, the demo, the full suite and CI in a dedicated PR.
