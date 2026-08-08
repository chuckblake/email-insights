---
name: conventions-testing
description: >-
  Load testing conventions before writing specs. Invoke when writing or modifying
  any RSpec spec file, creating fixtures, setting up test doubles, or debugging
  test failures. Triggers on: spec, test, rspec, fixture, factory, mock, stub,
  double, VCR, WebMock, Cuprite, system spec, request spec, model spec, job spec,
  channel spec, mailer spec, shared example, let, before, context, describe.
  Always invoke before writing any test code.
---

# Testing Conventions

**Always read overview.md first**, then the specific spec type doc.

## Before Writing Code

### Step 1: Read the overview (always)

| Doc | Why |
|-----|-----|
| `docs/conventions/testing/rspec/overview.md` | Critical rules, decision framework, anti-patterns — read this EVERY TIME |

### Step 2: Read the specific spec type

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/testing/rspec/model_specs.md` | Testing validations, scopes, methods, callbacks |
| `docs/conventions/testing/rspec/request_specs.md` | Testing controllers, HTTP endpoints, authorization |
| `docs/conventions/testing/rspec/system_specs.md` | End-to-end browser tests with Cuprite |
| `docs/conventions/testing/rspec/job_specs.md` | Testing background jobs, job chains, error handling |
| `docs/conventions/testing/rspec/channel_specs.md` | Testing Action Cable channels, subscriptions |
| `docs/conventions/testing/rspec/mailer_specs.md` | Testing email delivery, content, attachments |

### Step 3: Read supporting docs if needed

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/testing/rspec/fixtures.md` | Creating or modifying fixtures (we use fixtures, not factories) |
| `docs/conventions/testing/rspec/isolation.md` | Stubbing, mocking, VCR, WebMock, test doubles |
| `docs/conventions/testing/rspec/dry_patterns.md` | Shared examples, custom matchers, DRY test code |

## After Writing Code — Verify

- [ ] Fixtures used (not factories) for test data
- [ ] Spec follows the correct type's patterns from the convention doc
- [ ] No unnecessary mocking — use real objects where possible
- [ ] System specs use Cuprite conventions (not Selenium)
- [ ] Test isolation is correct (no leaking state between examples)
- [ ] Shared examples used where appropriate (not copy-pasted specs)
- [ ] VCR cassettes used for external API calls

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/testing/rspec/overview.md
  - docs/conventions/testing/rspec/[specific type].md
```
