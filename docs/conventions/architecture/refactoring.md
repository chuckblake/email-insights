# Refactoring


## 1. Refactor when it hurts -- never preemptively

Don't extract until a method is too long, a class too big, or logic is duplicated. Over-extraction is as bad as no extraction.

## 2. Extract methods named by intent, not mechanism

Break long methods (10+ lines, comments explaining sections, nested conditionals) into named pieces. Name by *why*, not *what*.

```ruby
# GOOD: extracted methods explain intent
def create
  @payment = Payment.create!(amount: calculate_amount, user: current_user)
  redirect_to @payment
end

private
def calculate_amount = apply_coupon(apply_annual_discount(params[:amount].to_f))
def apply_annual_discount(amt) = params[:plan] == "annual" ? amt * 0.8 : amt
def apply_coupon(amt)
  coupon = Coupon.active.find_by(code: params[:coupon])
  coupon ? [amt - coupon.discount_amount, 0].max : amt
end
```

```ruby
# BAD: one long method with inline comments
def create
  amount = params[:amount].to_f
  if params[:plan] == "annual"  # Apply discount
    amount = amount * 0.8
  end
  if params[:coupon].present?   # Apply coupon
    coupon = Coupon.find_by(code: params[:coupon])
    amount = [amount - coupon.discount_amount, 0].max if coupon&.active?
  end
  @payment = Payment.create!(amount: amount, user: current_user)
end
```

## 3. Replace local temp variables with query methods

Convert local variables into methods to make logic reusable and give names to computations.

```ruby
# GOOD: query methods are reusable
class Account < ApplicationRecord
  def display_status
    if paid? && !expired? then "Active"
    elsif paid? && expired? then "Expired"
    else "Free"
    end
  end

  def paid? = subscription_status == "active"
  def expired? = expires_at.present? && expires_at < Time.current
end
```

```ruby
# BAD: local temps hide reusable logic
def display_status
  expired = expires_at.present? && expires_at < Time.current
  paid = subscription_status == "active"
  if paid && !expired then "Active"
  elsif paid && expired then "Expired"
  else "Free"
  end
end
```

## 4. Move business logic from controllers to models

When a controller reads multiple model attributes to make a decision, that decision belongs on the model.

```ruby
# GOOD: logic on models, view calls @user.can_access_premium?
class User < ApplicationRecord
  def can_access_premium?
    !restricted? && account&.active_subscription?
  end
end
# Controller: def show; @user = current_user; end
```

```ruby
# BAD: controller computes domain logic
def show
  @user = current_user
  @can_access_premium = @user.account.subscription_status == "active" &&
                        @user.account.expires_at > Time.current &&
                        @user.role != "restricted"
end
```

## 5. Extract to the right kind of class

| Extract to | When |
|---|---|
| Service object | Multi-model operations, external API calls |
| Query object | Complex queries with multiple joins, conditions, or CTEs |
| Form object | Multi-model forms or validation distinct from any model |
| Concern | Cohesive behavior cluster within a model |

**Trigger:** Model exceeds ~300 lines with distinct behavior clusters.

## 6. Inline over-extractions back into the model

A service that wraps a single model call is pointless indirection. Fold it back.

```ruby
# GOOD: method on the model
class User < ApplicationRecord
  def deactivate!
    update!(active: false)
  end
end
# Controller: @user.deactivate!
```

```ruby
# BAD: unnecessary service
class Users::Deactivate
  def initialize(user:) = @user = user
  def call = @user.update!(active: false)
end
# Controller: Users::Deactivate.new(user: @user).call
```

## 7. Replace magic literals with named constants

Use named constants, enums, or `ActiveSupport::Duration`. Never leave bare numbers or strings with domain meaning.

```ruby
# GOOD
EXPIRY_WARNING_DAYS = 7
cookies[:utm] = { value: data.to_json, expires: 30.days.from_now }

# BAD
return unless days_remaining <= 7
cookies[:utm] = { value: data.to_json, expires: Time.current + 2592000 }
```

## 8. Group 3+ related parameters into a parameter object

```ruby
# GOOD
class SearchCriteria
  include ActiveModel::Model
  attr_accessor :query, :category, :min_price, :max_price, :sort_by, :sort_dir
end

def search(criteria) = # ...
```

```ruby
# BAD
def search(query, category, min_price, max_price, sort_by, sort_dir) = # ...
```

---

## Checklist

- [ ] No preemptive extractions -- refactored only when code is too long, complex, or duplicated
- [ ] Extracted methods named by intent (`apply_annual_discount`), not mechanism (`multiply_by_point_eight`)
- [ ] Temp variables replaced with query methods where the logic is reused
- [ ] Business logic lives on models, not in controllers
- [ ] Extractions use the right target (service, query object, form object, concern)
- [ ] No single-model-call services -- those belong as model methods
- [ ] No magic literals -- named constants, enums, or `ActiveSupport::Duration`
- [ ] Parameter lists of 3+ grouped into parameter objects
- [ ] Call chain stays shallow -- max 4 files to trace a request
