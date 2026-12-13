---
title: Deploy Email Insights from Command Center releases
status: implemented
priority: p1
created: 2026-12-13
effort: small
tags: [operations, render]
---

# Deploy Email Insights from Command Center releases

## Goal

Deploy the exact commit selected in Command Center when the release scheduler
pushes a version tag to GitHub. Keep ordinary main merges out of production.

## Plan

1. Add a tag-only workflow and test release selection and fast-forward safety.
2. Document the linked Render branch, release procedure and recovery steps.
3. Coordinate the Render shared Blueprint, service setting and vault project
   metadata. Verify a first release against GitHub, Render and the health check.
