# Schema Conventions


## Always ship schema changes, model accessors, fixtures, and views in the same PR

Never merge a migration without the corresponding accessor methods, fixture updates, and view changes. Splitting them across PRs creates a window where tests and views break.

```ruby
# GOOD — same PR contains all of these:

# 1. Migration
add_column :profiles, :summary, :jsonb
add_column :profiles, :criteria, :jsonb

# 2. Model accessors (same PR)
def summary_data = summary || {}
def criteria_data = criteria || {}

# 3. Fixtures updated to new structure (same PR)
# 4. Views use accessors (same PR)
```

```ruby
# BAD — migration in PR #1, accessors in PR #2
# Tests and views break between merges
```

## Always give JSONB/nullable accessors safe defaults

```ruby
# GOOD
def summary_data = summary || {}
def tags = data["tags"] || []
def score = data&.dig("score") || 0
```

```ruby
# BAD — nil propagates to views, causes NoMethodError
def summary_data = summary
def tags = data["tags"]
```

## Never add version checks for one-time migrations

Only add `v2?` guards if you are supporting multiple data formats long-term (6+ months). For one-time migrations, remove old code paths entirely.

```ruby
# GOOD — clean, single-format accessor
def description = summary_data["description"]
```

```ruby
# BAD — band-aid version check for a one-time migration
def description
  if v2?
    summary_data["description"]
  else
    data["description"]
  end
end
```

## Update ALL fixtures to the new format — use grep to verify zero old-format remnants

```bash
# Run before opening PR
grep -r "old_key:" spec/fixtures/ || echo "All clean"
grep -r "\.data\[" app/views/ || echo "No direct column access"
```

## Never reference JSONB internals in views — always use accessor methods

```erb
<%# GOOD %>
<%= @profile.investment_thesis %>

<%# BAD — breaks if data structure changes %>
<%= @profile.data["investment_thesis"] %>
```

## Test schema changes at three layers: model, null safety, and view rendering

```ruby
# 1. Accessor reads correct value from fixture
let(:profile) { profiles(:example_profile) }
it "reads description" do
  expect(profile.description).to eq("We focus on...")
end

# 2. Accessor handles nil/empty gracefully
it "returns empty hash when summary is nil" do
  profile = build(:profile, summary: nil)
  expect(profile.summary_data).to eq({})
end

# 3. View renders without error
it "displays profile page" do
  get admin_profile_path(profile)
  expect(response).to have_http_status(:success)
end
```

## Use two-step migrations for NOT NULL columns on populated tables

1. Add column as nullable. Deploy. Backfill.
2. Add NOT NULL constraint. Deploy.

```ruby
# Step 1
add_column :users, :timezone, :string

# Step 2 (after backfill)
change_column_null :users, :timezone, false
```

## Always make migrations reversible

Use `change` (auto-reversible) or define explicit `up`/`down` methods. Never write a migration that can only go forward.

---

## Checklist

- [ ] Migration, accessors, fixtures, and views are all in the same PR
- [ ] Nullable/JSONB accessors have safe defaults (`|| {}`, `|| []`)
- [ ] No `v2?` or format-version checks (unless supporting multiple formats long-term)
- [ ] `grep -r "old_key:" spec/fixtures/` returns zero results
- [ ] `grep -r "\.data\[" app/views/` returns zero results
- [ ] Tests cover: accessor values, nil/empty input, view rendering
- [ ] NOT NULL columns on populated tables use two-step migration
- [ ] All migrations are reversible
