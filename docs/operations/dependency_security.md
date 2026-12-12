---
title: "Dependency Security"
description: "Gem pinning policy, Dependabot cooldown (minimum package age), and bundler-audit — how this app defends against supply-chain attacks"
category: operations
applies_to: [dependencies, gems, bundler, dependabot, bundler-audit, supply-chain, security, ci]
last_updated: 2026-12-12
---

# Dependency Security

## Overview

The threat: a gem you depend on ships a malicious release — a maintainer's account is taken over, a build pipeline is compromised, or a typo-squat slips into a transitive dep. These attacks have short fuses (recent incidents lasted minutes to a few hours before being pulled), so the practical defenses are: **don't adopt brand-new releases the instant they're published**, **pin what you can pin**, and **scan for releases already known to be vulnerable**.

This app uses four controls, in layers:

| Control | What it does | Where | Reactive / Proactive |
|---------|--------------|-------|----------------------|
| **`Gemfile.lock` + SHA-pinned git deps** | Makes `bundle install` deterministic; freezes git deps to a reviewed commit | `Gemfile`, `Gemfile.lock` | — |
| **Dependabot `cooldown:`** | Withholds version-bump PRs until a release has aged past a window | `.github/dependabot.yml` | Proactive (time-based) |
| **`bundler-audit`** | Flags locked gem versions with known advisories, and insecure sources | `bin/ci`, GitHub CI `scan_ruby` job | Reactive (advisory-DB) |
| **`bin/lockfile-check`** | Fails CI if the `CHECKSUMS` `bundler (…)` entry doesn't match `BUNDLED WITH` (bundler version skew) | `bin/ci`, GitHub CI `scan_ruby` job | Reactive (integrity guard) |

They're additive: cooldown buys time before researchers have even published an advisory; `bundler-audit` catches the ones that already have a CVE/GHSA; `bin/lockfile-check` keeps the lockfile's own bundler self-checksum consistent so a Dependabot bump can't silently introduce version skew (see below).

---

## Pinning policy

- **`Gemfile.lock` is the source-of-truth pin.** Every gem resolves to an exact version (and every git dep to an exact `revision:`), so `bundle install` is reproducible across machines and CI. The lockfile is committed; never `bundle update` casually.
- **Top-level gems are intentionally *not* `~>`-constrained in the `Gemfile`.** The lockfile already gives reproducibility, and the real risk — `bundle update` jumping to an un-aged release — is handled by Dependabot cooldown (Dependabot is how updates normally land here). Adding pessimistic constraints to ~30 gems is high-churn for little gain; revisit if/when Bundler ships a native cooldown we adopt directly (see below). Tracked as deferred follow-up work.
- **Git/GitHub dependencies are pinned to a commit SHA (`ref:`), not a branch** — `prompt_engine`, `railspress-engine`, `action_version_preview`. A `ref:` pin means `bundle update <gem>` is a no-op; advancing one of these is a deliberate, reviewed `Gemfile` edit (bump the `ref:`, re-`bundle install`, commit the lockfile change). This protects against branch-HEAD drift and force-pushes.
  - **Exception: `rails`** tracks `github: "rails/rails", branch: "main"` on purpose — we intentionally run edge Rails. That's a framework-strategy decision, separate from supply-chain hygiene. If that changes, update this doc.

---

## Weekly Dependabot updates

Both ecosystems check the repository root weekly, with a limit of ten open version-update PRs each. The policy lives in [`.github/dependabot.yml`](../../.github/dependabot.yml).

- **Bundler** uses a three-day default cooldown (`default-days: 3`). The `minor-and-patch` group combines routine minor and patch updates. Review major upgrades individually.
- **GitHub Actions** groups all routine updates under `actions`. This repository configures no Actions cooldown. GitHub’s platform defaults may apply.
- **Security updates** bypass the routine groups and version-update cooldown. Review them promptly. Manual updates also bypass this scheduling policy.

See [GitHub's Dependabot options](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference) for grouping and cooldown behavior.

---

## Known-vulnerability scanning: `bundler-audit`

`bin/bundler-audit` wraps the [`bundler-audit`](https://github.com/rubysec/bundler-audit) gem (defaults to `check --update --config config/bundler-audit.yml`). It checks `Gemfile.lock` against the [ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db) for:

1. Gem versions with a known advisory (CVE/GHSA).
2. Insecure sources (`http://`, `git://`).

It runs in two places:

- **Local CI** — `bin/ci` runs it as the `Bundler Audit` stage (`bin/bundler-audit`), right after Brakeman.
- **GitHub CI** — the `scan_ruby` job in `.github/workflows/ci.yml` runs `bin/brakeman` then `bin/bundler-audit`.

It is **not** an aging mechanism — it has no concept of release age, so a malicious gem published today with no advisory yet passes cleanly. That's what the cooldown layer is for.

**Annotating a non-applicable advisory:** add the CVE/GHSA id to the `ignore:` list in `config/bundler-audit.yml`, with a comment explaining why it doesn't apply. Keep that list short and curated — every entry is a deliberate, reviewed exception.

---

## Lockfile bundler-version consistency: `bin/lockfile-check`

Bundler 4 writes a self-referential `bundler (<version>)` entry into the `CHECKSUMS` block — part of the same supply-chain hardening as the per-gem checksums. That entry must match `BUNDLED WITH`, or the lockfile is internally inconsistent.

The skew arises from **where the resolve runs**:

- Dev and CI both run **bundler 4.0.8** (`ruby/setup-ruby@v1` installs the version named in `BUNDLED WITH`).
- **Dependabot** resolves bundler bumps on GitHub infrastructure with a newer bundler (e.g. 4.0.11), which writes a `bundler (4.0.11)` checksum line into the lock it commits.

Locally and in CI, bundler runs in deployment/frozen mode (`bundler-cache: true` sets `bundle config --local deployment true`). In that mode bundler **refuses to rewrite** the foreign line but **exits 0** — it prints `Cannot write a changed lockfile while frozen` and proceeds. So the skew merges silently, then surfaces as churn: `bin/setup` runs a non-frozen `bundle install` on every new worktree, which *does* strip the foreign line, leaving `Gemfile.lock` modified before any work begins.

`bin/lockfile-check` closes this gap. It extracts `BUNDLED WITH` and the `CHECKSUMS` `bundler (…)` version and exits non-zero if they disagree. It runs first in `bin/ci` and as a step in the `scan_ruby` GitHub job, so a Dependabot bundler bump that introduces skew fails CI on its own PR instead of merging.

**Canonical bundler version is `4.0.8`** — it matches `BUNDLED WITH` and what dev/CI already run. Aligning down to 4.0.8 (rather than up to Dependabot's bundler) keeps dev/CI unchanged; only Dependabot is one version ahead, and the guard makes that visible at review time. When CI deliberately moves past 4.0.8, bump `BUNDLED WITH` and regenerate the lock together — a reviewed lockfile change, the same discipline as a `ref:` bump.

---

## Manual lockfile recovery

If a frozen install reports widespread dependency changes or exits with code 16, inspect the proposed lockfile for a missing `CHECKSUMS` header. The version check compares Bundler versions only. It can pass even when the header is missing.

1. Inspect the proposed dependency diff in a clean review branch. Use the Bundler version in `BUNDLED WITH`.
2. Regenerate the checksums with `bundle lock --add-checksums`. If the malformed file cannot be read, start with the last known good lockfile and reapply only the intended dependency change.
3. Check `git diff -- Gemfile.lock` for the restored header, expected pins and unrelated changes. Run `bin/lockfile-check` and then `BUNDLE_FROZEN=true bundle install`. Require both to pass.
4. Submit the corrected lockfile for review and wait for CI. If the diff includes unrelated upgrades, resolve those before merging. CI never rewrites a dependency branch.

---

## Not adopted (and why)

- **`gem.coop` registry-level 48h cooldown** (`source "https://beta.gem.coop/cooldown"`) — a community-run gem mirror that withholds releases newer than 48h. It's a beta third-party registry; repointing the primary gem source is a bigger, riskier change than warranted right now. Worth revisiting if Bundler-native cooldown stalls.
- **`~>` constraints on all top-level gems** — churn vs. benefit; see Pinning policy above.

---

## Troubleshooting

- **A routine gem update is missing.** Check the three-day cooldown, weekly schedule, open PR limit and existing grouped PRs.
- **The security scan fails.** Run `bin/bundler-audit` and inspect the reported advisory.
- **The lockfile check fails or a new checkout changes the lockfile.** Compare the Bundler checksum version with `BUNDLED WITH` and follow the manual recovery steps above.
- **"`image_processing` major-version bump (2.0+) breaks `db:schema:load` in CI."** `image_processing` 2.0 no longer bundles `ruby-vips` as a transitive dep. Active Storage's vips transformer is autoloaded and calls `require "ruby-vips"`, which requires the native `libvips` system library. Fix: (a) add `gem "ruby-vips", "~> 2.0", require: false` to the Gemfile (explicit dep; `require: false` prevents eager load in scan/lint where libvips isn't needed), and (b) add `sudo apt-get update && sudo apt-get install -y libvips-dev` as the first step of the CI `test` job (before `Set up Ruby`). Locally: `brew install vips`. Note that `apt-get update` is required before the install — Ubuntu package mirrors can serve stale packages that 404 for transitively pulled deps (observed with `libpoppler` on `ubuntu-latest` in June 2026). (Originating issue: the dependency-security review.)

---

## References

- [Dependabot options reference — `cooldown:`](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference)
- [GitHub Changelog — Dependabot minimum package age (2025-07-01)](https://github.blog/changelog/2025-07-01-dependabot-supports-configuration-of-a-minimum-package-age/)
- [ruby/rubygems#9113 — Bundler cooldown proposal](https://github.com/ruby/rubygems/discussions/9113)
- [rubysec/bundler-audit](https://github.com/rubysec/bundler-audit) · [ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db)
- [NextLink Labs — Enabling Dependency Cooldowns for Rails](https://nextlinklabs.com/resources/insights/defending-your-rails-app-enabling-dependency-cooldowns-to-prevent-supply-chain-attacks)
- Related files include `.github/dependabot.yml`, `.github/workflows/ci.yml`, `bin/ci`, `bin/bundler-audit`, `bin/lockfile-check`, `config/bundler-audit.yml` and `Gemfile`.
