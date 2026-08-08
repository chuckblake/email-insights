---
title: "Dependency Security"
description: "Gem pinning policy, Dependabot cooldown (minimum package age), and bundler-audit — how this app defends against supply-chain attacks"
category: operations
applies_to: [dependencies, gems, bundler, dependabot, bundler-audit, supply-chain, security, ci]
last_updated: 2026-05-12
---

# Dependency Security

## Overview

The threat: a gem you depend on ships a malicious release — a maintainer's account is taken over, a build pipeline is compromised, or a typo-squat slips into a transitive dep. These attacks have short fuses (recent incidents lasted minutes to a few hours before being pulled), so the practical defenses are: **don't adopt brand-new releases the instant they're published**, **pin what you can pin**, and **scan for releases already known to be vulnerable**.

This app uses three controls, in layers:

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

## Minimum package age ("cooldown")

Implemented via [Dependabot's `cooldown:` option](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference) in `.github/dependabot.yml`, on the `bundler` ecosystem:

```yaml
cooldown:
  default-days: 7
  semver-major-days: 14
  semver-minor-days: 7
  semver-patch-days: 3
```

Behavior:

- **Enforced, not advisory** — Dependabot *skips opening the version-bump PR* for any release inside its window. Once the release ages past the threshold, the PR appears as normal.
- **Security updates bypass cooldown** — if a release fixes a CVE/GHSA in the advisory DB, Dependabot opens the PR immediately. Cooldown only delays *routine* version bumps. (The residual gap: a patch fixing a not-yet-published zero-day will sit behind the cooldown until it's either advisory-tagged or someone bumps it manually.)
- **GitHub Actions bumps have no cooldown** — the `github-actions` ecosystem entry is left without a `cooldown:` block. The set of actions we use is small and well-known, and ecosystem support for `cooldown:` there was uncertain at the time this was set up; a bad `cooldown:` block can fail the whole `dependabot.yml`. Accepted.
- **Manual updates are not gated** — cooldown only constrains Dependabot's own PRs. To take an urgent, un-aged release (e.g. an out-of-band security fix that isn't advisory-tagged yet), bump the gem in `Gemfile`/`Gemfile.lock` by hand in a reviewed PR.

**Bundler-native cooldown does not exist yet.** As of May 2026 there is no `bundle config set cooldown N`, no `--cooldown` flag, and no `BUNDLE_COOLDOWN` — it's a design proposal ([ruby/rubygems#9113](https://github.com/ruby/rubygems/discussions/9113)) with no release target, and nothing in the Bundler 4.x line adds it. When it ships, adopt it (it would gate `bundle install`/`bundle update` directly, not just Dependabot's PRs) and update this doc.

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

## Dependabot lockfile regeneration drops the CHECKSUMS header: the auto-fixup workflow

When Dependabot bumps a gem it regenerates `Gemfile.lock` on GitHub's infrastructure with a
different bundler than our canonical 4.0.8. The regenerated lock is **missing the Bundler-4
`CHECKSUMS` section header**. The per-gem checksum lines are still present, but with no `CHECKSUMS`
header to introduce them, Bundler folds them into the preceding `DEPENDENCIES` section. The
direct-dependency set then parses as garbage, and frozen/deployment mode (`bundler-cache: true` sets
`bundle config --local deployment true`) aborts with **exit 16**:

```
Some dependencies were deleted from your gemfile, but the lockfile can't be updated
because frozen mode is set
You have added to the Gemfile:
* rails
... [essentially every top-level gem]
You have changed in the Gemfile:
* rails from `no specified source` to `https://github.com/rails/rails.git` (branch: main)
... [the 4 git-sourced gems]
```

This kills all three CI jobs (`scan`, `lint`, `test`) on **every** Dependabot PR. The "no specified
source" lines for the git-sourced gems are a downstream symptom of the same parse failure — the
committed lock's `GIT` stanzas are intact and identical to `main`. (`bin/lockfile-check` does **not**
catch this: it only compares the `bundler (…)` checksum line against `BUNDLED WITH`; it does not
assert the `CHECKSUMS` header exists.)

This is the more severe sibling of the bundler-version skew above — same root cause family
(Dependabot regenerates the lock on different bundler infra), but the whole header is gone rather
than one line being off.

### Fix: `.github/workflows/dependabot-lockfile-fixup.yml`

The fix corrects the **committed** lock (so the PR is green *and* `main` stays green after merge),
not just the in-runner build. A workflow gated to `github.actor == 'dependabot[bot]'`:

1. Checks out the PR head branch (with a write-capable token — see below) and sets up Ruby with the
   canonical bundler (`bundler-cache: false`, because a frozen `bundle install` would itself die on
   the broken lock).
2. Runs **`bundle lock --add-checksums`** — this restores the `CHECKSUMS` section header while
   preserving Dependabot's version bump and all existing pins (including the git `revision:`s — no
   `rails@main` drift). **Plain `bundle lock` is wrong**: it fixes `DEPENDENCIES` but discards the
   entire `CHECKSUMS` block, silently dropping the supply-chain hardening above.
3. Runs `bin/lockfile-check` as a self-check, then commits and pushes the corrected lock back to the
   PR branch only if it changed (idempotent — no empty commits).

The `actor == 'dependabot[bot]'` gate is also the **loop guard**: the fixup push is made by the
token's user (not `dependabot[bot]`), so the resulting `synchronize` event skips this workflow.

### Two required Dependabot secrets (repo-admin, out-of-band)

These live in **Settings → Secrets and variables → Dependabot** — *not* Actions secrets.
Dependabot-triggered runs only see *Dependabot* secrets, and they get a read-only `GITHUB_TOKEN`.

- **`DEPENDABOT_LOCKFILE_FIXUP_TOKEN`** — a fine-grained **PAT** with `contents: write` on this repo.
  Required because the default `GITHUB_TOKEN` is read-only on Dependabot runs **and** a `GITHUB_TOKEN`
  push does not re-trigger CI; a PAT push does. Prefer a PAT over a deploy key: the loop guard relies
  on the fixup push being attributed to a non-`dependabot[bot]` actor (so the `synchronize` event
  skips this workflow), which a PAT's user gives cleanly.
- **`RAILS_MASTER_KEY`** and **`RAILS_TEST_KEY`** — the `test` job reads these from `secrets.*`, which
  are empty on Dependabot runs unless added here. (Second in line — the `test` job is not even
  reached until the `bundle install` failure is fixed.)

> **Ordering matters.** Add `DEPENDABOT_LOCKFILE_FIXUP_TOKEN` **before** this workflow lands on
> `main`. If the workflow is live but the PAT is missing, every Dependabot PR runs the fixup, repairs
> the lock, then **fails to push** (read-only `GITHUB_TOKEN`) — adding a second red check instead of
> fixing the first. After the PAT is set and the workflow merges, validate with **one** non-urgent PR
> (e.g. `@dependabot rebase` a routine bump) and watch the fixup run → push → CI go green in situ,
> *then* rebase the rest.

### Manual fast-path (immediate unblock / fallback)

For an urgent PR (e.g. a security bump under a clock) or when the workflow isn't wired up yet, repair
the lock by hand — the same discipline as the reviewer step below:

```sh
gh pr checkout <PR>
bundle lock --add-checksums   # bundler 4.0.8; restores the CHECKSUMS header, keeps the bump
bin/lockfile-check            # confirm no skew
git commit -am "fix(deps): restore CHECKSUMS section in regenerated lockfile"
git push
```

CI re-runs under your (non-Dependabot) actor, so the `test` job sees the repo's Actions secrets and
goes green. Merge once green. (Originating issue: the dependency-security review.)

---

## Not adopted (and why)

- **`gem.coop` registry-level 48h cooldown** (`source "https://beta.gem.coop/cooldown"`) — a community-run gem mirror that withholds releases newer than 48h. It's a beta third-party registry; repointing the primary gem source is a bigger, riskier change than warranted right now. Worth revisiting if Bundler-native cooldown stalls.
- **`~>` constraints on all top-level gems** — churn vs. benefit; see Pinning policy above.

---

## Troubleshooting

- **"Dependabot won't update gem X."** It's inside its cooldown window — it'll open the PR once the release ages past the threshold (3 days for a patch, 7 for a minor, 14 for a major, 7 by default). If it's urgent and security-related, bump it manually in a reviewed PR.
- **"`bin/ci` passes locally but GitHub CI fails on gems."** Make sure you're on a current `bin/ci` (it now includes the `Bundler Audit` stage). Run `bin/bundler-audit` directly to see the advisory.
- **"`bundle update` advanced `prompt_engine` / `railspress-engine` / `action_version_preview`."** It shouldn't — they're `ref:`-pinned. If it did, you (or someone) changed the `ref:` in the `Gemfile`. That's the intended way to move them; just make sure it's reviewed.
- **"`bin/lockfile-check` failed: CHECKSUMS lists `bundler (X)` but BUNDLED WITH is 4.0.8."** A Dependabot bundler PR (or a resolve on a newer bundler) wrote a foreign bundler self-checksum. Regenerate the lock with the canonical bundler: from a checkout running bundler 4.0.8, run `bundle install`, confirm the only diff is the removed `bundler (X)` line, and commit. On a Dependabot PR, push that fix to the PR branch, or close it and let Dependabot reopen once its bundler catches up to ours.
- **"A new worktree shows `Gemfile.lock` modified before I've done anything."** Same root cause — the committed lock carries a foreign bundler checksum that `bin/setup`'s `bundle install` strips. Run `bin/lockfile-check`; if it fails, regenerate and commit the lock as above. (Originating issue: the dependency-security review.)
- **"Every Dependabot PR fails CI at `bundle install` exit 16 (`You have added to the Gemfile: …` for nearly every gem)."** Dependabot's regenerated lock is missing the `CHECKSUMS` section header. The `dependabot-lockfile-fixup.yml` workflow repairs new PRs automatically; an existing PR predating it needs `@dependabot rebase` (or recreate) to trigger the fixup. To unblock by hand: `gh pr checkout <PR>` → `bundle lock --add-checksums` → `bin/lockfile-check` → commit + push. See the "auto-fixup workflow" section above. (Originating issue: the dependency-security review.)
- **"`image_processing` major-version bump (2.0+) breaks `db:schema:load` in CI."** `image_processing` 2.0 no longer bundles `ruby-vips` as a transitive dep. Active Storage's vips transformer is autoloaded and calls `require "ruby-vips"`, which requires the native `libvips` system library. Fix: (a) add `gem "ruby-vips", "~> 2.0", require: false` to the Gemfile (explicit dep; `require: false` prevents eager load in scan/lint where libvips isn't needed), and (b) add `sudo apt-get update && sudo apt-get install -y libvips-dev` as the first step of the CI `test` job (before `Set up Ruby`). Locally: `brew install vips`. Note that `apt-get update` is required before the install — Ubuntu package mirrors can serve stale packages that 404 for transitively pulled deps (observed with `libpoppler` on `ubuntu-latest` in June 2026). (Originating issue: the dependency-security review.)

---

## References

- [Dependabot options reference — `cooldown:`](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference)
- [GitHub Changelog — Dependabot minimum package age (2025-07-01)](https://github.blog/changelog/2025-07-01-dependabot-supports-configuration-of-a-minimum-package-age/)
- [ruby/rubygems#9113 — Bundler cooldown proposal](https://github.com/ruby/rubygems/discussions/9113)
- [rubysec/bundler-audit](https://github.com/rubysec/bundler-audit) · [ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db)
- [NextLink Labs — Enabling Dependency Cooldowns for Rails](https://nextlinklabs.com/resources/insights/defending-your-rails-app-enabling-dependency-cooldowns-to-prevent-supply-chain-attacks)
- Related: `.github/dependabot.yml`, `.github/workflows/ci.yml`, `.github/workflows/dependabot-lockfile-fixup.yml`, `bin/ci`, `bin/bundler-audit`, `bin/lockfile-check`, `config/bundler-audit.yml`, `Gemfile`. Originating issues: ENG-61 (cooldown + bundler-audit), the dependency-security review (`bin/lockfile-check`), the dependency-security review (CHECKSUMS-header fixup workflow).
