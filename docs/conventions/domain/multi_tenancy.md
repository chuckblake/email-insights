# Multi-Tenancy Conventions


## Model structure

```
Account has_many :users, has_many :payments
User    belongs_to :account, has_many :sessions
```

One user, one account. No `Membership` join model. No multi-account switching. Roles (`user`, `admin`) are global, not per-account, and carry product meaning only; operator access (admin panel, impersonation) is the separate global `users.staff` boolean.

## Always access account via `current_user.account` -- never from params or `Current`

There is no `Current.account`. The account is always derived from the authenticated user.

```ruby
# Good
@account = current_user.account

# Bad -- cross-tenant risk, no authorization
@account = Account.find(params[:account_id])

# Bad -- do not add Current.account
class Current < ActiveSupport::CurrentAttributes
  attribute :account  # Don't do this
end
```

## Scope all tenant-owned queries through `current_user.account` -- never use unscoped `find`

Every query for tenant-owned data must go through the account association.

```ruby
# Good
def index
  @reports = current_user.account.reports
end

def show
  @report = current_user.account.reports.find(params[:id])
end

# Bad -- can access any tenant's data
def show
  @report = Report.find(params[:id])
end
```

## Never use `default_scope` for tenant scoping

Default scopes hide intent, break admin queries, and create subtle bugs when `Current` is not set.

```ruby
# Bad -- fragile, hides intent, breaks in background jobs
class Report < ApplicationRecord
  default_scope { where(account_id: Current.account&.id) }
end

# Good -- explicit association on every query
current_user.account.reports.where(status: :active)
```

## Give every tenant-scoped model `belongs_to :account` with a database index

```ruby
class Report < ApplicationRecord
  belongs_to :account
end

# Migration
add_index :reports, [:account_id, :created_at]
```

## Auto-create account on registration -- never require account selection at signup

The `User` model creates a default account from the email prefix when none is provided.

```ruby
# Good -- in User model
belongs_to :account, autosave: true
before_validation :create_default_account, on: :create, unless: :account_id?

def create_default_account
  self.account = Account.new(
    name: email_address.to_s.split("@").first.presence || "New Account"
  )
end

# Bad -- users should not pick accounts at signup
class RegistrationsController < ApplicationController
  def create
    @account = Account.find(params[:account_id])
    @user = @account.users.build(user_params)
  end
end
```

## Put subscription logic on `Account`, not `User`

A paid account benefits all its users. Subscription state (`paid?`, `subscription_expired?`, `days_until_expiry`) and payments belong to `Account`.

```ruby
# Good
current_user.account.paid?
current_user.account.days_until_expiry

# Bad -- subscription belongs on Account
current_user.paid?
```

## Admin controllers are cross-tenant by design

Admin views query `Account.all` and `User.all` directly -- they are not scoped.

```ruby
class Admin::AccountsController < Admin::BaseController
  def index
    @accounts = Account.all  # Admin is cross-tenant
  end
end
```

---

## Checklist

- [ ] Account accessed via `current_user.account`, never from params or `Current`
- [ ] All tenant-owned queries scoped through `current_user.account.association`
- [ ] No `default_scope` for tenant filtering
- [ ] Every tenant-scoped model has `belongs_to :account` with an index
- [ ] Account auto-created on registration from email prefix
- [ ] Subscription/payment logic lives on `Account`, not `User`
- [ ] Admin controllers query across all tenants unscoped
