---
title: Request Specs
description: Testing controllers via request specs with full middleware stack — routing, auth, and response verification
category: convention
applies_to: [rspec, testing, controllers, requests]
last_updated: 2026-03-16
---


# Request Specs

Always use `type: :request`. Never use `type: :controller` -- controller specs are deprecated and bypass middleware.

---

## 1. Always Group by HTTP Action

Top-level `describe` names the resource. Nested `describe` names the verb and path.

**Good:**
```ruby
RSpec.describe "Recipes", type: :request do
  describe "GET /recipes" do; end
  describe "GET /recipes/:id" do; end
  describe "POST /recipes" do; end
  describe "PATCH /recipes/:id" do; end
  describe "DELETE /recipes/:id" do; end
end
```

**Bad:**
```ruby
describe "listing recipes" do; end      # obscures which endpoint
describe "recipe management" do; end
```

---

## 2. Always Use context Blocks for Auth State

Name contexts: "as a guest", "as the owner", "as an admin", "as non-owner".

**Good:**
```ruby
describe "PATCH /recipes/:id" do
  context "as the owner" do
    it "updates the recipe" do
      patch recipe_path(recipe, as: users(:alice)),
            params: { recipe: { name: "Updated" } }
      expect(recipe.reload.name).to eq("Updated")
    end
  end

  context "as a guest" do
    it "redirects to sign in" do
      patch recipe_path(recipe), params: { recipe: { name: "Nope" } }
      expect(response).to redirect_to(new_session_path)
    end
  end
end
```

**Bad:**
```ruby
it "handles authorization" do
  patch recipe_path(recipe), params: { recipe: { name: "Guest" } }
  expect(response).to redirect_to(new_session_path)
  patch recipe_path(recipe, as: users(:bob)), params: { recipe: { name: "Bob" } }
  expect(response).to have_http_status(:not_found)  # two outcomes, one test
end
```

---

## 3. Never Exceed 3 Nesting Levels

`describe` (resource) > `describe` (action) > `context` (scenario). If you need a fourth, collapse into the `it` description.

**Good:**
```ruby
context "as the owner" do
  it "creates recipe with valid params when category exists" do; end
end
```

**Bad:**
```ruby
context "as the owner" do        # Level 3
  context "with valid params" do   # Level 4 -- too deep
    context "when category exists" do  # Level 5 -- way too deep
```

---

## 4. Test HTTP Concerns, Not Business Logic

Request specs verify status codes, redirects, auth, and persistence. Business logic belongs in model specs.

**Good:**
```ruby
it "creates recipe and redirects" do
  expect {
    post recipes_path(as: user), params: { recipe: { name: "Pie" } }
  }.to change(user.recipes, :count).by(1)
  expect(response).to redirect_to(recipe_path(Recipe.last))
end
```

**Bad:**
```ruby
# Nutrition calculations belong in spec/models/recipe_spec.rb
it "calculates the correct nutrition score" do
  post recipes_path(as: user), params: { recipe: { name: "Pie", ingredients: [...] } }
  expect(Recipe.last.nutrition_score).to eq(85)
end
```

---

## 5. Always Use Symbolic Status Codes

**Good:**
```ruby
expect(response).to have_http_status(:ok)
expect(response).to have_http_status(:created)
expect(response).to have_http_status(:not_found)
expect(response).to have_http_status(:unprocessable_content)
```

**Bad:**
```ruby
expect(response.status).to eq(200)  # magic numbers
expect(response.status).to eq(422)
```

---

## 6. Data Verification Patterns

| Operation | Assertion pattern                           |
|-----------|---------------------------------------------|
| Create    | `expect { post ... }.to change(Model, :count).by(1)` |
| Update    | `expect(record.reload.field).to eq("new")` |
| Delete    | `expect { delete ... }.to change(Model, :count).by(-1)` |

### Update -- always call reload

**Good:**
```ruby
it "updates the recipe name" do
  patch recipe_path(recipe, as: user), params: { recipe: { name: "New" } }
  expect(recipe.reload.name).to eq("New")
end
```

**Bad:**
```ruby
expect(Recipe.last.name).to eq("New")  # fragile, depends on ordering
```

---

## 7. Authorization Patterns

### Owner-only: return :not_found (never :forbidden -- that leaks resource existence)

```ruby
context "as non-owner" do
  it "returns not found" do
    patch recipe_path(recipe, as: users(:bob)),
          params: { recipe: { name: "Hacked" } }
    expect(response).to have_http_status(:not_found)
  end
end
```

### Admin-only

```ruby
context "as a regular user" do
  it "returns not found" do
    get admin_users_path(as: users(:alice))
    expect(response).to have_http_status(:not_found)
  end
end
```

### Guest redirect

```ruby
context "as a guest" do
  it "redirects to sign in" do
    get recipes_path
    expect(response).to redirect_to(new_session_path)
  end
end
```

---

## 8. Authentication Patterns

### Custom auth (bcrypt sessions) -- use the `as:` helper

```ruby
post recipes_path(as: users(:alice)), params: { recipe: { name: "Pie" } }
```

### Devise -- include integration helpers

```ruby
include Devise::Test::IntegrationHelpers
before { sign_in users(:admin) }
```

### Token auth (APIs)

```ruby
get api_recipes_path, headers: { "Authorization" => "Bearer #{api_token}" }
```

---

## 9. Always Use response.parsed_body for JSON

Never call `JSON.parse(response.body)` -- `response.parsed_body` (Rails 7.1+) does it automatically.

**Good:**
```ruby
body = response.parsed_body
expect(body["name"]).to eq("Pie")
expect(body["errors"]).to include("Name can't be blank")
```

---

## 10. Never Use before(:all) with ActiveRecord Data

Records created in `before(:all)` live outside the per-example transaction and leak across examples.

**Bad:**
```ruby
before(:all) { @recipe = Recipe.create!(name: "Shared Pie", user: users(:alice)) }
```

Use `let`, `let!`, fixtures, or `before(:each)` instead.

---

## Quality Checklist

- [ ] Uses `type: :request`, not `type: :controller`
- [ ] Grouped by HTTP action: `describe "POST /recipes"`
- [ ] Auth contexts explicit: "as a guest", "as the owner", "as an admin"
- [ ] Nesting depth 3 levels or fewer
- [ ] Status codes use symbols: `:ok`, `:not_found`, `:unprocessable_content`
- [ ] Creates assert `change().by(1)`
- [ ] Updates assert with `reload`
- [ ] Deletes assert `change().by(-1)`
- [ ] Non-owner access returns `:not_found`, not `:forbidden`
- [ ] Guest access redirects to sign-in
- [ ] No business logic tested here (belongs in model/service specs)
- [ ] No `before(:all)` with ActiveRecord data
- [ ] JSON responses use `response.parsed_body`
