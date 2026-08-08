# Route Naming Conventions


## Use standard Rails resource naming -- never override with `as:`

Let Rails generate route helpers. Custom `as:` names break grep-ability and confuse new developers.

```ruby
# Good
resources :accounts

# Bad -- custom names create unreadable helpers
resources :accounts, as: :managed_accounts, path: "accounts" do
  resources :reports, as: :account_reports
end
# managed_account_account_reports_path(a) -- unreadable
```

## Use `resource` (singular) for one-per-user; `resources` (plural) for collections

| The user has... | Use | Example |
|----------------|-----|---------|
| Exactly one (session, profile, registration) | `resource` | `resource :session` |
| A collection (passwords, posts, reports) | `resources` | `resources :passwords` |
| Settings sub-pages | `resource` (each) | `resource :general, only: [:show, :update]` |

```ruby
# Good
resource :session              # session_path -> /session
resource :registration         # new_registration_path -> /registration/new
resources :passwords           # passwords_path -> /passwords

# Bad -- implies the user manages multiple sessions
resources :sessions            # sessions_path, session_path(id)
```

## Group related routes under `namespace`, not custom path prefixes

Use `namespace` when routes share a controller directory and URL prefix.

```ruby
# Good
namespace :admin do
  root to: "dashboard#index"    # admin_root_path -> /admin
  resources :users              # admin_users_path -> /admin/users
  resources :accounts           # admin_accounts_path -> /admin/accounts
end

namespace :settings do
  root to: "general#show"
  resource :general, only: [:show, :update], controller: "general"
  resource :password, only: [:show, :update], controller: "password"
end
```

## Use `collection` and `member` for custom actions on resources

`collection` = no ID required. `member` = ID required.

```ruby
resources :users do
  collection { get :search }                                    # search_admin_users_path
  post :impersonate, to: "impersonations#create", on: :member  # impersonate_admin_user_path(user)
end
```

## Mount engines behind a constraint object, not inside a namespace

Mounting inside `namespace :admin` prefixes all engine routes with `/admin`, breaking engine internals.

```ruby
# Good -- constraint gates access without altering paths
constraints AdminConstraint do
  mount MissionControl::Jobs::Engine => "/jobs"
  mount Railspress::Engine => "/railspress"
end

# Bad -- breaks engine route helpers
namespace :admin do
  mount MissionControl::Jobs::Engine => "/jobs"
end
```

## Nest webhook endpoints under a `webhooks` namespace with `create` actions

```ruby
# Good
namespace :webhooks do
  post "stripe", to: "stripe#create"
end

# Bad -- no namespace grouping, non-RESTful action name
post "/stripe_webhook", to: "webhooks#stripe"
```

## Never name a namespace as the singular of a resource at the same level

This creates competing route helpers that shadow each other.

```ruby
# Bad -- :account namespace vs :accounts resource collide
namespace :account do
  resource :settings
end
resources :accounts
```

## Use domain language in route names -- match what the business calls it

Once a term is chosen, commit to it across routes, controllers, and models.

```ruby
# Good -- business says "refund"
resources :orders do
  post :refund, on: :member
end

# Bad -- generic programming term
resources :orders do
  post :reverse_payment, on: :member
end
```

## Use runtime config checks for conditional routes, never generator flags

Template files must not reference generator flags. Use `Rails.application.config` checks.

```ruby
# Good -- runtime check
if Rails.application.config.app_demo_enabled
  namespace :app_demo do
    root to: "dashboard#index"
    resources :streams, only: [:index, :create, :destroy]
  end
end

# Bad -- generation-time ERB (template must not know about flags)
<% if flag_enabled?(:app_demo) %>
  namespace :app_demo do ... end
<% end %>
```

---

## Checklist

- [ ] Singular `resource` for one-per-user objects (session, registration, settings pages)
- [ ] Plural `resources` only for collections
- [ ] No `as:` overrides on resources
- [ ] Admin and settings routes wrapped in `namespace`
- [ ] Engines mounted with `constraints`, not inside `namespace`
- [ ] Webhooks nested under `namespace :webhooks` with `#create` actions
- [ ] No namespace/resource singular-plural collisions at the same level
- [ ] Domain language in route names matches business terminology
- [ ] Conditional routes use runtime config, not generator flags
