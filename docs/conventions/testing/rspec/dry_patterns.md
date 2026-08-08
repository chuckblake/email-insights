---
title: DRY Patterns and Storage Specs
description: Balancing DRY principles in tests with let/let!, shared examples, and Active Storage spec patterns
category: convention
applies_to: [rspec, testing, active-storage]
last_updated: 2026-04-01
---


# DRY Patterns and Storage Specs

In tests, favor clarity over compression. Some repetition is acceptable if each example reads top-to-bottom without jumping to other files.

---

## 1. Default to let, Reserve let! for Side Effects

| Use `let`  | Use `let!`                                         |
|------------|-----------------------------------------------------|
| Default    | Record must exist in DB before the test runs         |
| Lazy-eval  | Even if the test never references the variable       |

**Good:**
```ruby
let(:user) { users(:alice) }       # lazy, runs only when referenced

let!(:recent_order) { Order.create!(user: users(:alice), created_at: 1.hour.ago) }
# Must exist for scope query to find it
```

**Bad:**
```ruby
let!(:user) { users(:alice) }      # eager for no reason
let!(:coupon) { coupons(:discount) }  # eager AND only used in one test
```

---

## 2. Keep Shared Examples Focused on One Behavior

Name shared examples as a behavior. Never use them for entire test suites.

**Good -- `spec/support/shared_examples/authentication.rb`:**
```ruby
RSpec.shared_examples "requires authentication" do
  it "redirects to login" do
    expect(response).to redirect_to(sign_in_path)
  end
end

# Usage:
context "as a guest" do
  before { get recipes_path }
  it_behaves_like "requires authentication"
end
```

**Good -- with parameters:**
```ruby
RSpec.shared_examples "paginatable" do |path, params: {}|
  it "returns paginated results" do
    get path, params: params.merge(page: 1, per_page: 10)
    expect(response.parsed_body["meta"]["page"]).to eq(1)
  end
end
```

**Bad -- shared example covering CRUD:**
```ruby
RSpec.shared_examples "a CRUD resource" do  # too broad, hides everything
```

---

## 3. Never Nest Shared Contexts More Than One Level

**Good -- `spec/support/shared_contexts/authenticated_user.rb`:**
```ruby
RSpec.shared_context "authenticated user" do
  let(:current_user) { users(:alice) }
  before { sign_in current_user }
end
```

**Bad:**
```ruby
RSpec.shared_context "authenticated user" do
  include_context "base setup"        # invisible dependency chain
  include_context "with account"
  include_context "with permissions"  # impossible to trace
end
```

---

## 4. Extract Custom Matchers After 3 Occurrences

Put custom matchers in `spec/support/matchers/`. Always include a `failure_message`.

**Project matchers:**
```ruby
# spec/support/matchers/be_recent.rb
RSpec::Matchers.define :be_recent do
  match { |record| record.created_at > 5.minutes.ago }
  failure_message do |record|
    "expected #{record.class}##{record.id} to be recent, created_at was #{record.created_at}"
  end
end

# spec/support/matchers/have_error_on.rb
RSpec::Matchers.define :have_error_on do |attribute|
  match { |record| record.valid?; record.errors[attribute].any? }
  failure_message do |record|
    "expected error on :#{attribute}, errors were: #{record.errors.full_messages}"
  end
end

# spec/support/matchers/be_valid_json.rb
RSpec::Matchers.define :be_valid_json do
  match { |string| JSON.parse(string); true rescue JSON::ParserError; false }
end
```

**Usage:**
```ruby
expect(order).to be_recent
expect(User.new(name: nil)).to have_error_on(:name)
expect(response.body).to be_valid_json
```

---

## 5. Split Support Modules by Concern

One module per concern in `spec/support/`. Never create a monolithic helpers file.

**Good:**
```ruby
# spec/support/authentication_helper.rb
module AuthenticationHelper
  def sign_in(user)
    post session_path, params: { email: user.email, password: "password" }
  end
  def sign_in_as_admin = sign_in(users(:admin))
end
RSpec.configure { |c| c.include AuthenticationHelper, type: :request }

# spec/support/json_helper.rb
module JsonHelper
  def json_body = response.parsed_body
  def json_errors = json_body["errors"]
end
RSpec.configure { |c| c.include JsonHelper, type: :request }
```

**Bad:**
```ruby
module Helpers  # 200 methods covering every concern
  def sign_in(user); end
  def json_body; end
  def mock_stripe_charge; end
end
```

---

## 6. aggregate_failures Is On by Default

`spec/support/aggregate_failures.rb` enables aggregate_failures globally. Every example reports **all** assertion failures, not just the first. No per-example tag needed.

**Default behavior -- all failures reported:**
```ruby
it "returns recipe details" do
  get api_recipe_path(recipe), headers: auth_headers
  body = response.parsed_body
  expect(response).to have_http_status(:ok)
  expect(body["name"]).to eq("Pie")
  expect(body["ingredients"]).to be_an(Array)
end
```

**To disable for a specific example** (rare -- only when early failure makes later assertions meaningless):
```ruby
it "creates and returns resource", aggregate_failures: false do
  post api_recipes_path, params: { recipe: attrs }
  # If this fails, the assertions below are meaningless
  expect(response).to have_http_status(:created)
  expect(response.parsed_body["id"]).to be_present
end
```

**Still bad -- three examples making the same HTTP request:**
```ruby
it "returns ok" do; post ...; expect(response)...; end
it "sets email" do; post ...; expect(User.last.email)...; end
it "sets name" do; post ...; expect(User.last.name)...; end
```

---

## 7. describe Names Things, context Names Conditions

| Block     | Names                        | Prefix convention                     |
|-----------|------------------------------|---------------------------------------|
| `describe`| Methods, nouns               | `.class_method`, `#instance_method`   |
| `context` | Conditions                   | "with", "when", "as", "without"       |

**Good:**
```ruby
describe "#apply_coupon" do
  context "with a valid coupon" do; end
  context "with an expired coupon" do; end
end
```

**Bad:**
```ruby
context "#apply_coupon" do         # context should not name a method
  describe "valid coupon" do       # describe should not name a condition
```

---

## 8. Always Define Setup at the Narrowest Scope

If only one context uses a variable, define it there -- not at the top of the file.

**Good:**
```ruby
describe "#apply_coupon" do
  let(:order) { Order.create!(user: user, product: products(:widget)) }

  context "with a percentage coupon" do
    let(:coupon) { coupons(:twenty_percent) }
    it "applies the percentage discount" do; end
  end
end
```

**Bad:**
```ruby
# Top-level wall of let declarations -- 80 lines above where they are used
let(:coupon) { coupons(:twenty_percent) }   # only used in one context
let(:other_order) { ... }                   # only used once
```

---

## 9. Never Exceed 3 Nesting Levels

`describe` (subject) > `describe` (method) > `context` (condition). Collapse deeper nesting into the `it` description.

```ruby
# Good: collapsed
context "with tax" do
  it "applies reduced rate for digital goods in California" do; end
end
```

---

## 10. DAMP Over DRY When in Doubt

**Extract:** setup mechanics (signing in, building params, configuring stubs).

**Do not extract:** setup that makes a test self-contained and readable.

**Rule of thumb:** if a reader can understand the test by reading only the `it` block and its immediate `context`, you have the right balance.

**Good -- DAMP, each test tells its own story:**
```ruby
it "rejects expired coupons" do
  order = Order.create!(user: users(:alice), product: products(:widget))
  expect { order.apply_coupon(coupons(:expired)) }.to raise_error(Order::CouponExpiredError)
end
```

**Bad -- over-DRY, three files to understand one test:**
```ruby
include_context "order with coupon"  # what is this? opens 3 files
it "applies discount" do
  order.apply_coupon(coupon)  # where do these come from?
end
```

---

## 11. Never Use before(:all) with ActiveRecord

Records created in `before(:all)` persist outside the per-example transaction. Use `let`, `let!`, or `before(:each)`.

---

## Storage Specs

### Test attachments at the right level

| Level   | Method                                           |
|---------|--------------------------------------------------|
| Model   | `user.avatar.attach(io: File.open(...), ...)`   |
| Request | `fixture_file_upload("avatar.png", "image/png")` |
| System  | `attach_file "Avatar", Rails.root.join("spec/fixtures/files/avatar.png")` |

### Always test fallback behavior for optional attachments

```ruby
it "returns default avatar URL when no avatar attached" do
  expect(users(:alice).avatar).not_to be_attached
  expect(users(:alice).avatar_url).to eq("/images/default_avatar.png")
end
```

### Clean storage after suite in spec/support/active_storage.rb

```ruby
RSpec.configure do |config|
  config.after(:suite) { FileUtils.rm_rf(ActiveStorage::Blob.service.root) }
end
```

Keep fixture files small (1x1 pixel PNG) in `spec/fixtures/files/`.

---

## Quality Checklist

- [ ] `let` is default; `let!` only when record must pre-exist
- [ ] Shared examples focused on one behavior
- [ ] Shared contexts never nested more than one level
- [ ] Custom matchers in `spec/support/matchers/` with failure messages
- [ ] Support modules split by concern, not one giant file
- [ ] `aggregate_failures` is on by default — no per-example tag needed (disable with `aggregate_failures: false` when early failure makes later assertions meaningless)
- [ ] `describe` names things, `context` names conditions
- [ ] Setup at narrowest scope
- [ ] Nesting depth 3 levels or fewer
- [ ] No `before(:all)` with ActiveRecord data
- [ ] Tests readable without opening other files (DAMP over DRY)
- [ ] Storage uses `fixture_file_upload` (request) / `attach_file` (system)
- [ ] Fixture files small, stored in `spec/fixtures/files/`
- [ ] Optional attachment fallback behavior tested
