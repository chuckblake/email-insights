---
title: Admin pitfalls — repeated repair causes
domain: admin
status: active
---

# Admin pitfalls — repeated repair causes

## What it is

One-line rules for mistakes that already cost a cb terminal run a repair round in this area; each names the run it came from. Read them before planning or changing code here.

## Rules

- Answer lookup misses on admin pages that show private content with find_by and the static 404 page, never with exception-driven find, which renders diagnostics containing the content. — when: adding an admin page that shows private records — origin: EMA-26, run 2dfe2859
- Answer a missing or mismatched admin record that holds private mail with find_by and the static 404 page, never an exception that renders Rails diagnostic HTML. — when: adding an admin page that shows stored private content — origin: EMA-26, run 2dfe2859
- Select admin paginator links by exact text; the numbered page link and Next share one href, so a bare href selector is ambiguous. — when: writing specs that click admin pagination links — origin: EMA-29, run d2dab54d
