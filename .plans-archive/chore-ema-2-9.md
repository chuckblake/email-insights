---
title: Email Insights webhook coverage, test performance and CI maintenance
status: implemented
priority: p2
created: 2026-12-12
tags: [testing, ci, dependencies]
---

Keep the production app and package versions unchanged. Ship the eight claimed issues together.

- [x] EMA-2 and EMA-3. Exercise the real Stripe verifier offline and check both Postmark request logs with synthetic markers.
- [x] EMA-4 and EMA-5. Retain the lockfile guard, remove automated branch repair, group weekly updates and document recovery.
- [x] EMA-6 and EMA-8. Support both Cuprite cookie setters, isolate admin sessions and report the active driver before reset.
- [x] EMA-7. Use one Herb wrapper in the local, runner and GitHub checks. Verify a malformed template fails.
- [x] EMA-9. Limit setup and queued jobs while preserving the end-to-end Monday Experiment.

## Verification

The initial sequential runs were slower under rising machine load. For the comparison below, alternate the base revision `6d00e589` and this branch on the same host, switching which version runs first each round. Use one worker, prebuilt CSS, one warm-up per version and six measured runs per version. Each run starts a fresh process. RSpec example times include setup and teardown.

```sh
bin/agent-rspec run spec/system/admin/panels_spec.rb spec/system/admin_runs_monday_experiment_spec.rb \
  --order defined -e 'Debug Panel is not visible by default' -e 'Admin runs the Monday Experiment' \
  --format json --out tmp/measure.json
```

| Median duration | Base | Changed |
| --- | ---: | ---: |
| Default debug panel | 2.471 s | 1.825 s |
| Monday Experiment | 4.101 s | 3.925 s |

All 24 measured examples passed. Timing varies with host load, particularly for the Monday Experiment. Use `SYSTEM_SPEC_TIMING=1` to see driver budgets and the fixture, analysis and mail job durations. Keep timings diagnostic.

Use `bin/terminal-suite` for the full suite. The weekly review shows the chosen experiment and customer result. The pilot report shows aggregate approval and handoff metrics. EMA-1 stays separate.
