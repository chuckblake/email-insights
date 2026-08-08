---
title: Model Specs
description: Conventions for writing model specs — structure, public API testing, fixture usage, and POODR message testing
category: convention
applies_to: [rspec, testing, models]
last_updated: 2026-03-16
---


# Model Specs

Organize every model spec file in this order: validations, scopes, class methods, instance methods.

---

## 1. One Outcome Per Example

Always test exactly one logical outcome per `it` block. Multiple `expect` calls are fine when they describe the same outcome.

**Good:**
```ruby
it "requires a nickname" do
  user = User.new(nickname: nil)
  expect(user).to be_invalid
  expect(user.errors[:nickname]).to include("can't be blank")
end
```

**Bad:**
```ruby
it "is valid and validates everything correctly" do
  expect(@user).to be_valid
  @user.nickname = nil
  expect(@user).to be_invalid
  @user.email = nil
  expect(@user).to be_invalid  # which validation broke?
end
```

---

## 2. Validation Testing

Always check the specific error on the specific field -- `be_invalid` alone does not tell you why.

### Presence

```ruby
it "requires a nickname" do
  user = User.new(nickname: nil)
  expect(user).to be_invalid
  expect(user.errors[:nickname]).to include("can't be blank")
end
```

### Uniqueness -- use fixtures for the existing record

```ruby
it "requires unique email" do
  existing = users(:alice)
  user = User.new(email: existing.email)
  expect(user).to be_invalid
  expect(user.errors[:email]).to include("has already been taken")
end
```

### Scoped uniqueness -- two examples: reject within scope, allow across scopes

```ruby
it "requires unique slug within the same account" do
  existing = projects(:alpha_dashboard)
  project = Project.new(slug: existing.slug, account: existing.account)
  expect(project).to be_invalid
  expect(project.errors[:slug]).to include("has already been taken")
end

it "allows duplicate slugs across different accounts" do
  existing = projects(:alpha_dashboard)
  project = Project.new(slug: existing.slug, account: accounts(:beta))
  project.valid?
  expect(project.errors[:slug]).to be_empty
end
```

### Format -- separate valid and invalid examples

```ruby
it "rejects invalid email formats" do
  user = User.new(email: "not-an-email")
  expect(user).to be_invalid
  expect(user.errors[:email]).to include("is invalid")
end
```

Never loop over values in a single example -- when it fails, you cannot tell which input caused it.

---

## 3. Scope Testing

Always test scopes with include/exclude assertions. Always test the empty case.

**Good:**
```ruby
describe ".published" do
  it "returns published articles" do
    expect(Article.published).to include(articles(:published))
  end

  it "excludes draft articles" do
    expect(Article.published).not_to include(articles(:draft))
  end
end
```

**Bad -- counting is fragile:**
```ruby
it "works" do
  expect(Article.published.count).to eq(2)  # breaks on new fixture
end
```

For ordered scopes, assert ordering explicitly:

```ruby
it "returns articles in descending chronological order" do
  results = Article.recent
  expect(results.first.created_at).to be > results.last.created_at
end
```

---

## 4. Method Testing

### Class methods -- one example per search path

```ruby
describe ".search" do
  it "finds users by name" do
    expect(User.search("alice")).to include(users(:alice))
  end

  it "returns empty when nothing matches" do
    expect(User.search("zzzznotfound")).to be_empty
  end
end
```

### Instance methods -- assert outcomes, never mock the object under test

**Good:**
```ruby
describe "#archive!" do
  it "sets archived_at to the current time" do
    user = users(:alice)
    freeze_time { user.archive!; expect(user.archived_at).to eq(Time.current) }
  end
end
```

**Bad:**
```ruby
it "archives the user" do
  expect(user).to receive(:update!).with(archived_at: anything)  # mocking self
  user.archive!
end
```

### Calculations -- use fixtures with real data, never stub internals

**Good:**
```ruby
it "returns the percentage of completed tasks" do
  project = projects(:half_done)
  expect(project.completion_percentage).to eq(50.0)
end
```

**Bad:**
```ruby
allow(project).to receive(:tasks_count).and_return(10)  # tests arithmetic, not behavior
```

---

## 5. Callback Testing

Always test callbacks through observable effects. Never test the callback mechanism itself.

**Good:**
```ruby
it "normalizes email to lowercase" do
  user = User.new(email: "TEST@EXAMPLE.COM")
  user.save!
  expect(user.email).to eq("test@example.com")
end
```

**Bad:**
```ruby
expect(user).to receive(:normalize_email)  # verifies message, not outcome
expect(User._save_callbacks.map(&:filter)).to include(:normalize_email)  # Rails internals
```

---

## 6. Predicate Methods

Always use `be_*` matchers for predicate methods. RSpec converts `be_admin` to `admin?` automatically.

**Good:**
```ruby
expect(users(:admin)).to be_admin
expect(users(:alice)).not_to be_admin
```

**Bad:**
```ruby
expect(users(:admin).admin?).to eq(true)  # worse failure message
```

---

## 7. POODR Message Testing

Classify every method call by direction and type. Each category has exactly one testing rule.

| Message Direction | Type    | Test Rule                          |
|-------------------|---------|------------------------------------|
| Incoming query    | Query   | Assert return **value**            |
| Incoming command  | Command | Assert **side effects**            |
| Outgoing command  | Command | Assert message is **sent** (spy)   |
| Outgoing query    | Query   | Do **NOT** test                    |
| Self-sent         | Either  | Do **NOT** test (private)          |

### Incoming query -- test return value

```ruby
it "returns title with author name" do
  expect(recipes(:published).display_title).to eq("Pasta Carbonara by Julia")
end
```

### Incoming command -- test side effects

```ruby
it "marks the recipe as published" do
  recipe = recipes(:draft)
  recipe.publish!
  expect(recipe.reload).to be_published
end
```

### Outgoing command -- use spy pattern

```ruby
it "sends a notification to the author" do
  notifier = instance_double(NotificationService, notify: true)
  publisher = RecipePublisher.new(notifier:)
  publisher.call(recipes(:draft))
  expect(notifier).to have_received(:notify).with(
    user: recipes(:draft).author, message: a_string_including("published")
  )
end
```

### Outgoing query -- do NOT test (test your return value instead)

### Self-sent / private -- do NOT test (test the public API that calls them)

```ruby
# Good: test through public API
it "strips leading whitespace on assignment" do
  recipe = recipes(:published)
  recipe.title = "  Pasta"
  expect(recipe.title).to eq("Pasta")
end
```

---

## 8. Never Test Rails Declarations

Never test associations, delegation, or Shoulda matchers. They restate the model file without proving behavior.

**Bad:**
```ruby
expect(User.reflect_on_association(:account).macro).to eq(:belongs_to)
it { is_expected.to have_many(:projects) }
it { is_expected.to validate_presence_of(:email) }
```

If an association is missing, a scope, method, or controller spec will catch it.

---

## Quality Checklist

- [ ] Each example tests exactly one outcome
- [ ] All tests use `expect` syntax (no `should`)
- [ ] Fixtures used instead of `create`/`build` factories
- [ ] No `send` calls to private methods
- [ ] No tests for associations or Rails declarations
- [ ] Scopes have both include and exclude assertions
- [ ] Scopes test the empty case
- [ ] Callbacks tested through observable effects
- [ ] Predicate methods use `be_*` matchers
- [ ] No mocking/stubbing of the object under test
- [ ] `describe` blocks organized: validations, scopes, class methods, instance methods
- [ ] Each test targets exactly one POODR message category
- [ ] Incoming queries assert return values
- [ ] Incoming commands assert state changes
- [ ] Outgoing commands use spy pattern
- [ ] Outgoing queries are NOT tested
