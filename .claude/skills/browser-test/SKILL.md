---
name: browser-test
description: Visually verify pages in development with agent-browser, including optional dev-user session bootstrap when available.
argument-hint: "<url>"
user-invocable: true
---

# Browser Test

Visually verify pages using `agent-browser`.

## Preflight

1. Confirm `agent-browser` is installed.
2. Confirm local app is running.
3. If available, use dev login endpoint (`POST /dev/login_as`) for fast auth.

If dev login endpoint is unavailable, log in through the normal UI flow.

## Basic Flow

1. Open target URL.
2. Authenticate (dev login helper or normal login).
3. Verify current URL and page state.
4. Capture screenshots.
5. Close browser session.

## Commands

```bash
agent-browser open http://localhost:3000
agent-browser get url
agent-browser screenshot --full /tmp/browser-test.png
agent-browser close
```

## Dev Login Shortcut (optional)

Use only if the app supports `/dev/login_as` in development.

```bash
agent-browser eval --stdin <<'EVALEOF'
// submit POST /dev/login_as with csrf, user_id, redirect_to
EVALEOF
```
