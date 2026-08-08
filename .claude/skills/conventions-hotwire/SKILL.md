---
name: conventions:hotwire
description: >-
  Load Hotwire conventions before writing code. Invoke when working with Turbo
  Streams, Turbo Frames, Turbo Drive, Stimulus controllers, Action Cable
  broadcasting, real-time updates, or any interactive UI behavior. Triggers on:
  turbo stream, turbo frame, stimulus, controller, broadcast, cable, channel,
  stream, real-time, live update, optimistic, lazy load, turbo drive.
---

# Hotwire Conventions

Load these conventions before writing Turbo or Stimulus code.

## Before Writing Code

**Always re-read these docs now, even if you read them earlier in this session.** Long conversations compress earlier context — "already loaded" is not a substitute for reading the files again.

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/hotwire/turbo_streams.md` | Turbo Stream responses, replace vs update, DOM IDs |
| `docs/conventions/hotwire/turbo_frames.md` | Turbo Frames, lazy loading, frame navigation |
| `docs/conventions/hotwire/turbo_drive.md` | Turbo Drive configuration, navigation, caching |
| `docs/conventions/hotwire/stimulus_patterns.md` | Stimulus controller patterns, lifecycle, targets, values |
| `docs/conventions/hotwire/stimulus_communication.md` | Controller communication, outlets, custom events |
| `docs/conventions/hotwire/stimulus_turbo_integration.md` | Combining Stimulus with Turbo, event handling |
| `docs/conventions/hotwire/background_broadcast_updates.md` | Broadcasting from background jobs |
| `docs/conventions/hotwire/optimistic_ui.md` | Optimistic updates, instant feedback patterns |
| `docs/conventions/hotwire/hotwire_performance.md` | Performance patterns, lazy loading, debouncing |
| `docs/conventions/hotwire/hotwire_media.md` | Media handling with Hotwire, file uploads |

**For broadcasting, also read the system architecture doc:**

| System Doc | When to Read |
|-----------|-------------|
| `docs/background_broadcasting.md` | Action Cable setup, stream naming, full broadcast flow |

## After Writing Code — Verify

- [ ] DOM IDs are consistent and predictable for Turbo Stream targeting
- [ ] Stimulus controllers follow lifecycle conventions (connect, disconnect, cleanup)
- [ ] Turbo Streams use the correct action (replace vs update vs append)
- [ ] Broadcasting uses correct stream names and channel patterns
- [ ] Stimulus values/targets are properly declared
- [ ] No Turbo Frame breakage (frames have matching IDs, lazy frames have src)

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/hotwire/[files you read]
```
