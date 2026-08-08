---
title: Fixtures
description: Using Rails fixtures over factories for fast, predictable test data setup
category: convention
applies_to: [rspec, testing, fixtures]
last_updated: 2026-03-16
---


# Fixtures

Always use Rails fixtures. Never add FactoryBot or any factory gem.

---

## 1. Always Use Fixtures Over Factories

Fixtures load once per suite via transactional rollback. They are fast, predictable, and force you to think about your domain upfront.

**Good:**
```ruby
RSpec.describe RecipeService do
  fixtures :accounts, :users, :recipes
  let(:user) { users(:alice) }
  let(:recipe) { recipes(:published) }
end
```

**Bad:**
```ruby
let(:user) { create(:user, email: "test@example.com") }  # FactoryBot is banned
```

---

## 2. Always Use Boring Defaults

Every fixture should be valid with minimal attributes. Save interesting data for fixtures that need it.

**Good:**
```yaml
# spec/fixtures/users.yml
alice:
  account: default
  email: alice@example.com
  password_digest: <%= BCrypt::Password.create("password") %>
  role: user
  active: true
```

**Bad:**
```yaml
alice:
  # ... plus bio, avatar_url, timezone, notification_preferences, last_login_at
  # Nobody asked for these
```

---

## 3. Always Name Fixtures by State or Role

Fixture names tell the reader why the fixture exists.

**Good:**
```yaml
published:
  title: Chocolate Cake
  status: published

draft:
  title: Secret Recipe
  status: draft

account_owner:
  email: owner@example.com
  role: owner
```

**Bad:**
```yaml
recipe_one:
  title: Recipe One
user1:
  email: user1@example.com
```

---

## 4. Always Reference Associations by Fixture Label

Rails resolves labels to foreign keys at load time. Never hardcode IDs.

**Good:**
```yaml
first_comment:
  body: Great recipe!
  user: alice
  recipe: published
```

**Bad:**
```yaml
first_comment:
  body: Great recipe!
  user_id: 1
  recipe_id: 42
```

---

## 5. Use omap for Self-Referential Associations

Guarantees parent is inserted before child.

**Good:**
```yaml
# spec/fixtures/categories.yml
--- !omap
- root:
    name: All Recipes
    parent: null
- desserts:
    name: Desserts
    parent: root
- cakes:
    name: Cakes
    parent: desserts
```

**Bad -- no omap, insertion order is not guaranteed:**
```yaml
cakes:
  parent: desserts  # may be inserted before desserts exists
```

---

## 6. Use FixtureSet.identify for Polymorphic Associations

Polymorphic associations need both `_type` and `_id`. Use `ActiveRecord::FixtureSet.identify` to resolve labels.

**Good:**
```yaml
on_recipe:
  body: Looks delicious!
  commentable_type: Recipe
  commentable_id: <%= ActiveRecord::FixtureSet.identify(:published) %>
```

**Bad:**
```yaml
on_recipe:
  commentable_type: Recipe
  commentable_id: 1  # hardcoded, breaks when fixtures change
```

---

## 7. Use ERB Only for Passwords and FixtureSet.identify

Never write loops or conditionals in fixture ERB.

**Good:**
```yaml
alice:
  password_digest: <%= BCrypt::Password.create("password") %>
attachment:
  record_id: <%= ActiveRecord::FixtureSet.identify(:alice) %>
```

**Bad:**
```yaml
<% 10.times do |i| %>
user_<%= i %>:
  email: user<%= i %>@example.com
<% end %>
```

---

## 8. Use YAML Aliases for Shared Attributes

Use anchors (`&name`) and aliases (`*name`) with merge keys (`<<:`).

**Good:**
```yaml
defaults: &defaults
  role: user
  active: true
  account: default

alice:
  <<: *defaults
  email: alice@example.com

bob:
  <<: *defaults
  email: bob@example.com

inactive_user:
  <<: *defaults
  email: inactive@example.com
  active: false
```

---

## 9. Never Use destroy_all or delete_all

Fixtures have foreign key relationships. Wiping tables causes `ActiveRecord::InvalidForeignKey`. Transactional rollback handles cleanup.

**Bad:**
```ruby
before { User.destroy_all }
before(:each) { Comment.destroy_all; Recipe.destroy_all }
```

---

## 10. When to Create Records Dynamically

Use `create!` or `Model.new` only in these specific situations:

| Situation                      | Example                                          |
|--------------------------------|--------------------------------------------------|
| Testing uniqueness validations | `User.new(email: users(:alice).email)`           |
| Testing record creation itself | `expect { post ... }.to change(Recipe, :count).by(1)` |
| Testing relative count changes | `expect { delete ... }.to change(Recipe, :count).by(-1)` |
| Testing values derived from input | `Recipe.create!(title: "My Recipe"); expect(recipe.slug)...` |

Never test absolute counts -- they break when fixtures change:

```ruby
# Bad
expect(Recipe.count).to eq(3)
```

---

## 11. File Organization

One fixture file per model, named after the table. Three to five fixtures per model. Keep files short.

```
spec/fixtures/
  accounts.yml
  users.yml
  recipes.yml
  comments.yml
  categories.yml
  sessions.yml
```

Always declare fixture dependencies explicitly:

```ruby
RSpec.describe RecipeService do
  fixtures :accounts, :users, :recipes, :comments
end
```

Never use `fixtures :all` -- it creates silent coupling to unrelated fixtures.

---

## Quality Checklist

- [ ] Every fixture valid with minimal attributes (boring defaults)
- [ ] Names describe state or role, not sequence numbers
- [ ] Associations use fixture labels, not hardcoded IDs
- [ ] Self-referential models use `omap`
- [ ] Polymorphic associations use `FixtureSet.identify`
- [ ] ERB limited to password digests and `FixtureSet.identify`
- [ ] YAML aliases reduce duplication
- [ ] No `destroy_all` or `delete_all` anywhere in test setup
- [ ] Dynamic records only for uniqueness, creation, counts, or derived values
- [ ] Three to five fixtures per model, not twenty
- [ ] Fixture dependencies declared explicitly with `fixtures :model_name`
