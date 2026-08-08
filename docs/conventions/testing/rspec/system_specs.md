---
title: System Specs
description: Browser-based system specs with rack_test and Cuprite driver selection, stable test selectors, and flakiness prevention
category: convention
applies_to: [rspec, testing, system-specs, capybara]
last_updated: 2026-04-01
---
# System Specs

Use system specs sparingly. One well-written system spec replaces a dozen poorly-scoped ones. Push edge cases and validations down to model or request specs.

---

## 1. Always Pick the Lightest Driver

| Feature needs JavaScript? | Driver      | Speed   |
|---------------------------|-------------|---------|
| No                        | `rack_test` | ~10x faster |
| Yes (Turbo, Stimulus)     | `cuprite`   | Slower  |

**Good:**
```ruby
# HTML-only form flow
RSpec.describe "Recipe Management", type: :system do
  before { driven_by(:rack_test) }
  it "creates a new recipe" do; end
end

# JS-dependent interaction
RSpec.describe "Inline Editing", type: :system do
  before { driven_by(:cuprite) }
  it "updates the field without a page reload" do; end
end
```

**Bad:**
```ruby
# cuprite for a page with zero JavaScript
before { driven_by(:cuprite) }
it "displays the about page" do
  visit about_path
  expect(page).to have_content("About Us")
end
```

---

## 2. Only Test Happy Paths in System Specs

System specs verify the full stack holds together. Push validations and error branches to model/request specs.

**Good -- system spec for the happy path:**
```ruby
it "creates a new recipe" do
  visit new_recipe_path
  fill_in "Name", with: "Apple Pie"
  click_button "Create Recipe"
  expect(page).to have_content("Recipe was successfully created")
end
```

**Bad -- testing validation messages through the browser:**
```ruby
it "shows error when name is blank" do
  fill_in "Name", with: ""
  click_button "Create Recipe"
  expect(page).to have_content("Name can't be blank")  # belongs in model spec
end
```

---

## 3. Always Assert at Each Checkpoint

When a multi-step spec fails, you need to know which step broke.

**Good:**
```ruby
it "creates and publishes a recipe" do
  visit new_session_path
  fill_in "Email", with: users(:alice).email
  fill_in "Password", with: "password"
  click_button "Sign In"
  expect(page).to have_content("Signed in")           # checkpoint 1

  visit new_recipe_path
  fill_in "Name", with: "Apple Pie"
  click_button "Create Recipe"
  expect(page).to have_content("successfully created") # checkpoint 2

  click_button "Publish"
  expect(page).to have_css(".status-badge", text: "Published") # checkpoint 3
end
```

**Bad:**
```ruby
# No intermediate assertions -- if final assert fails, was it login? create? publish?
```

---

## 4. Always Use Stable Selectors

Anchor interactions and assertions to IDs, `data-*` attributes, or `aria-label` -- never positional indices or exact text strings.

| Selector type      | Stability | Use when                  |
|--------------------|-----------|---------------------------|
| `#id`              | Best      | Interactive elements      |
| `data-*` attribute | Good      | No natural ID available   |
| Form label         | Good      | `fill_in` / `attach_file`|
| Exact text match   | Fragile   | Avoid -- one copy edit breaks it |
| Positional index   | Worst     | Never                     |

**Good:**
```ruby
find("#reveal-tab-settings").click
expect(page).to have_css("#reveal-panel-settings:not(.hidden)")
within("#user-table") { expect(page).to have_content("alice@example.com") }
```

**Bad:**
```ruby
expect(page).to have_content("You have successfully created a new recipe!")  # copy edit breaks this
all("a")[3].click  # layout change breaks this
```

Add IDs to interactive elements in views specifically to support testing -- this is infrastructure, not premature optimization.

```erb
<a href="#" id="reveal-tab-settings"
   data-action="click->reveal#match"
   data-reveal-match-param="settings">Settings</a>
```

---

## 5. Never Call sleep

Capybara finders and matchers already wait up to `Capybara.default_max_wait_time`. For slow operations, increase wait on the specific matcher.

**Good:**
```ruby
click_button "Submit"
expect(page).to have_content("Saved")
expect(page).to have_css(".result-card", wait: 10)  # explicit wait for slow ops
```

**Bad:**
```ruby
sleep 3
expect(page).to have_content("Saved")
```

For cuprite, use `page.driver.wait_for_network_idle` instead of sleep.

---

## 6. Always Use Programmatic Auth -- Reserve UI Login for Auth Specs

Three helpers are available, with a clear hierarchy:

| Helper | Use when | Speed |
|--------|----------|-------|
| `sign_in_as(user)` | Any spec needing an authenticated user | Fast (signed cookie) |
| `set_session(key: value)` | Session-based state: anonymous tokens, feature flags, onboarding | Fast (backdoor endpoint) |
| `login_as(user)` | **Only** when testing the login/registration/signup flow itself | Slow (fills form, clicks button) |

### Default -- programmatic sign-in (most specs)

```ruby
before { sign_in_as(users(:alice)) }
```

### Session-based state (anonymous flows, feature flags)

```ruby
before { set_session(user_token: "abc123", onboarding_step: 2) }
```

### UI login (only for auth flow specs)

```ruby
# Use ONLY when the login flow itself is what you're testing
it "logs in and redirects to dashboard" do
  visit new_session_path
  fill_in "Email", with: users(:alice).email_address
  fill_in "Password", with: "password"
  click_button "Sign in"
  expect(page).to have_current_path(root_path)
end
```

Never duplicate login steps across individual `it` blocks.

---

## 7. Keep Multi-Step Workflows in a Single it Block

Capybara resets state between examples. Never split a workflow across separate `it` blocks.

**Good:**
```ruby
it "completes the onboarding wizard" do
  login_as(users(:new_user))
  visit onboarding_path

  fill_in "Company Name", with: "Acme Corp"
  click_button "Next"
  expect(page).to have_css("#step-2.active")

  check "Email notifications"
  click_button "Next"
  expect(page).to have_css("#step-3.active")

  click_button "Finish"
  expect(page).to have_current_path(dashboard_path)
end
```

**Bad:**
```ruby
it "completes step 1" do; end
it "completes step 2" do; end  # state from step 1 is gone
```

---

## 8. Always Use within() for Ambiguous Pages

Scope interactions and assertions to specific page regions to prevent false matches.

```ruby
within(".sidebar") { click_link "Settings" }
within("#user-table") do
  expect(page).to have_content("alice@example.com")
  expect(page).to have_no_content("bob@example.com")
end
```

---

## 9. File Upload Patterns

### rack_test -- use attach_file with fixture path

```ruby
attach_file "Avatar", Rails.root.join("spec/fixtures/files/avatar.png")
```

### cuprite -- target the hidden file input for JS uploaders

```ruby
find("#dropzone-input", visible: false).set(
  Rails.root.join("spec/fixtures/files/report.pdf")
)
```

Store fixture files in `spec/fixtures/files/`. Keep them small (1x1 pixel PNG).

---

## 10. Cuprite-Specific Tools

### wait_for_network_idle -- after Turbo Stream or AJAX actions

```ruby
click_button "Save"
page.driver.wait_for_network_idle
expect(page).to have_css(".success-banner")
```

### debug -- pause with Chrome DevTools (remove before committing)

```ruby
page.driver.debug  # opens DevTools, pauses spec
```

---

## 11. System Specs Are Excluded from Default Runs

System specs are excluded from `rake spec` via file pattern. This keeps the fast feedback loop fast.

**Run system specs:**

```bash
rake spec:system                # only system specs
rake spec:all                   # full suite including system specs
bin/agent-rspec run spec/system/  # specific files via agent
```

---

## 12. Testing Turbo Stream Broadcasts

`system_helper.rb` configures the `async` Action Cable adapter (not the default `:test` adapter which silently swallows broadcasts). This means Turbo Stream broadcasts from background jobs reach the browser via WebSocket.

**Pattern for testing broadcast-driven updates:**

```ruby
include ActiveJob::TestHelper

it "submits form and sees broadcast update" do
  visit some_path

  fill_in "Content", with: "New content here"
  click_button "Submit"

  # Form submission enqueues a job — Turbo Stream response shows skeleton
  expect(page).to have_css(".skeleton-loader")

  # Run the job inline — it calls broadcast_replace_to
  perform_enqueued_jobs

  # Wait for broadcast to reach browser and replace DOM
  expect(page).to have_content("New content here", wait: 10)
end
```

**Key points:**
- `perform_enqueued_jobs` runs jobs synchronously in the test thread
- The async adapter delivers broadcasts via WebSocket to the Cuprite browser
- Use `wait:` on assertions to give the broadcast time to arrive
- Stub external services (AI, APIs) but let the job pipeline run for real

---

## 13. Timing Budgets

`spec/support/system_spec_timing.rb` enforces timing budgets on system specs. When a spec exceeds its budget, a warning is printed to stderr and the example is auto-tagged `:slow`.

| Driver | Budget | Override env var |
|--------|--------|-----------------|
| `rack_test` | 2 seconds | `SYSTEM_SPEC_BUDGET_RACK_TEST` |
| `cuprite` | 5 seconds | `SYSTEM_SPEC_BUDGET_CUPRITE` |

**Budgets are warnings, not failures.** Different machines have different speeds. The warning helps catch regressions; it does not break CI.

**When a spec exceeds its budget, investigate:**

1. **Inflated `wait:` params** — don't add `wait:` matching `Capybara.default_max_wait_time` (currently 5s). It's redundant and adds timeout on failure runs.
2. **Unnecessary JS driver** — if the spec doesn't need JavaScript, switch to `rack_test` for ~10x speedup.
3. **Too many page transitions** — combine related assertions within one page visit. Use `within()` to scope.
4. **Missing programmatic auth** — UI login is 2-3s per spec. Use `sign_in_as(user)` unless testing the login flow itself.

**Filter slow specs:**
```bash
bin/agent-rspec run spec/system/ --tag ~slow  # Skip slow-tagged specs
```

---

## Quality Checklist

- [ ] Driver matches need: `rack_test` for HTML-only, `cuprite` only when JS required
- [ ] Spec covers happy-path workflow, not validation edge cases
- [ ] Assertions at each meaningful checkpoint
- [ ] Selectors are stable: IDs, `data-*` attributes, labels -- not brittle text
- [ ] Views add IDs to interactive elements for test targeting
- [ ] No `sleep` calls anywhere
- [ ] Auth handled in `before` block or helper, not duplicated
- [ ] Multi-step workflows in a single `it` block with checkpoints
- [ ] `within()` scoping used when page has ambiguous elements
- [ ] Fixture files small and stored in `spec/fixtures/files/`
- [ ] No `debug` or `binding.pry` left in committed code
- [ ] System specs complete within timing budget (2s rack_test, 5s cuprite)
