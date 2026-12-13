---
title: Collect beta feedback and show responses to staff (EMA-19 through EMA-21)
status: implemented
priority: p1
created: 2026-12-13
tags: [onboarding, survey, admin]
---

## Goal

Ask anonymous early-access leads about their work and show the responses to staff.

## Plan

1. Add a nullable survey migration, shared catalog, strict validation and first-commit-wins writes.
2. Show the survey, optional follow-up and confirmation at the token URL.
3. Add a read-only staff list and document the changed public and staff flows.
4. Exercise concurrency, CSRF, privacy, authorization and rendering, then run the suite and CI.
