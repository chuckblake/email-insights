---
title: RSpec Conventions Overview
description: Non-negotiable rules for writing RSpec tests — fixtures over factories, no extra gems, no editing helpers
category: convention
applies_to: [rspec, testing]
last_updated: 2026-04-01
---
# RSpec Conventions Overview

---

## 1. Never Edit rails_helper.rb or spec_helper.rb

These files are configured by the generator. Never add configuration, hooks, or shared contexts to them.

## 2. Never Add Testing API Gems

The generator ships a complete test stack. Never add FactoryBot, Faker, DatabaseCleaner, Shoulda Matchers, or any other testing API gem to the Gemfile.

The Gemfile includes infrastructure tooling (`parallel_tests`, `test-prof`) — these are execution and profiling tools, not testing APIs. They don't change how you write tests.

**Ad-hoc profiling with test-prof** (no configuration needed):
```bash
TAG_PROF=type bin/agent-rspec suite           # Time breakdown by spec type
EVENT_PROF=sql.active_record bin/agent-rspec suite  # SQL time per suite/example
```

## 3. Always Use Fixtures, Not Factories

Fixtures load once per suite and use transactional rollback. They are fast and predictable.

**Good:**
```ruby
user = users(:admin)
expect(user).to be_admin
```

**Bad:**
```ruby
user = create(:user, admin: true)  # FactoryBot is banned
```

## 4. Use Rake Tasks for Test Execution

Rake tasks handle test execution with consistent patterns. Agents use `bin/agent-rspec` for baseline/post/diff workflows.

### Developer commands

```bash
rake spec              # Default suite (excludes system specs)
rake spec:all          # Full suite including system specs
rake spec:system       # Only system specs (Cuprite)
rake spec:unit         # Models, jobs, mailers, channels
rake spec:requests     # Request specs only
rake spec:parallel     # Full suite across CPU cores
```

### Agent commands

```bash
bin/agent-rspec run spec/models/user_spec.rb  # Fast feedback on specific files
bin/agent-rspec baseline my-feature-name      # Full suite baseline before work
bin/agent-rspec post my-feature-name          # Full suite after work
bin/agent-rspec diff my-feature-name          # Compare baseline vs post
bin/agent-rspec suite                         # Full suite with db:test:prepare
bin/agent-rspec parallel                      # Full suite across CPU cores
```

Full-suite commands (`suite`, `baseline`, `post`) automatically show the **5 slowest examples** via `--profile 5`.

The `diff` command categorizes failures as `OUR_SPEC` (our test file), `OUR_CODE` (our implementation), or `UNRELATED` (pre-existing). Fix `OUR_*` failures immediately. Document `UNRELATED` failures in `plans/test-fixes/`.

See the `agent-rspec` skill for the full workflow.

## 5. Always Use expect Syntax

The `should` syntax is deprecated. Use `expect().to` exclusively.

**Good:**
```ruby
expect(user.valid?).to be true
```

**Bad:**
```ruby
user.valid?.should be_true
```

---

## Decision Table: Which Spec Type

| What you are testing       | Spec type     | Key file pattern               |
|----------------------------|---------------|--------------------------------|
| Data and business logic    | Model         | `spec/models/*_spec.rb`        |
| HTTP endpoints             | Request       | `spec/requests/*_spec.rb`      |
| User interface workflows   | System        | `spec/system/*_spec.rb`        |
| Background processing      | Job           | `spec/jobs/*_spec.rb`          |
| Email content and headers  | Mailer        | `spec/mailers/*_spec.rb`       |
| File uploads/attachments   | Storage/Model | `spec/models/*_spec.rb`        |
| Real-time (Action Cable)   | Channel       | `spec/channels/*_spec.rb`      |
| External service isolation | Stubs/VCR     | within any spec type           |

### Testing strategy for new features

1. Start with **model specs** -- validations, scopes, business logic.
2. Add **request specs** -- HTTP status codes, auth, response bodies.
3. Add **system specs** for critical happy-path UI flows only.

### Testing strategy for APIs

1. **Request specs** for every endpoint.
2. **Job specs** for async processing.
3. **Mailer specs** for notifications.

---

## What to Test vs What to Skip

| Test these                                        | Never test these                            |
|---------------------------------------------------|---------------------------------------------|
| Validations                                       | Rails internals (`has_many`, `belongs_to`)  |
| Business logic methods                            | Private methods                             |
| Scopes                                            | Implementation details                      |
| HTTP status codes                                 | Associations via `reflect_on_association`    |
| Authentication and authorization                  | Every possible edge case                    |
| Happy path + one critical edge case               | Performance characteristics                 |

**Good -- tests business logic:**
```ruby
it "marks the account as active" do
  account = accounts(:inactive)
  account.activate
  expect(account).to be_active
end
```

**Bad -- tests Rails internals:**
```ruby
it "has many users" do
  expect(Account.reflect_on_association(:users).macro).to eq(:has_many)
end
```

---

## Critical Anti-Patterns

### Never use destroy_all or delete_all in tests

Fixtures have foreign key relationships. Wiping tables causes cascade violations.

**Bad:**
```ruby
before { User.destroy_all }  # FK violation
```

### Never duplicate fixture data with inline create!

If a fixture provides an admin user, use the fixture.

**Good:**
```ruby
sign_in users(:admin)
get admin_dashboard_path
expect(response).to have_http_status(:ok)
```

**Bad:**
```ruby
admin = User.create!(name: "Admin", email: "a2@example.com", admin: true, account: accounts(:default))
sign_in admin
```

### Never assert exact record counts

Counts break when fixtures change. Assert membership or relative change.

**Good:**
```ruby
expect(User.active).to include(users(:admin))
expect { account.users.create!(attrs) }.to change(account.users, :count).by(1)
```

**Bad:**
```ruby
expect(User.active.count).to eq(3)  # breaks when a fixture is added
```

---

## Quality Checklist

- [ ] No edits to `rails_helper.rb` or `spec_helper.rb`
- [ ] No new testing API gems in `Gemfile` (infrastructure gems like parallel_tests, test-prof are OK)
- [ ] All test data from fixtures, not factories or inline `create!`
- [ ] `expect().to` syntax everywhere, no `should`
- [ ] Each `it` block tests one logical outcome
- [ ] No `destroy_all`, `delete_all`, or table-clearing in `before` blocks
- [ ] No hard-coded record counts dependent on fixture state
- [ ] No tests for Rails internals or private methods
- [ ] `aggregate_failures` is on by default — all assertion failures reported per example
- [ ] Specs run green with `--fail-fast`
