# Architecture


## 1. Put business logic on models, not in controllers

Models own validations, scopes, state queries, and state transitions. Controllers only authenticate, call a model method, and respond.

```ruby
# GOOD: logic on the model
class Account < ApplicationRecord
  def paid?
    subscription_status == "active" && expires_at > Time.current
  end

  def days_until_expiry
    return nil unless expires_at
    (expires_at.to_date - Date.current).to_i
  end
end
```

```ruby
# BAD: logic leaked into controller
class AccountsController < ApplicationController
  def show
    @account = Account.find(params[:id])
    @is_paid = @account.subscription_status == "active" && @account.expires_at > Time.current
    @days_left = (@account.expires_at.to_date - Date.current).to_i if @account.expires_at
  end
end
```

**Smell:** Controller reads multiple model attributes to make a decision. That decision belongs on the model.

## 2. Model every action as a RESTful resource

A "publish" action becomes `PublicationsController#create`. A "cancel" becomes `CancellationsController#create`. Never add custom verb actions to existing controllers.

```ruby
# GOOD: dedicated resource controller
# routes: resources :publications, only: [:create, :destroy]
class PublicationsController < ApplicationController
  def create
    @article = Article.find(params[:article_id])
    @article.publish!
    redirect_to @article, notice: "Published."
  end
end
```

```ruby
# BAD: custom actions on the articles controller
class ArticlesController < ApplicationController
  def publish
    @article = Article.find(params[:id])
    @article.update!(published: true, published_at: Time.current)
    redirect_to @article
  end

  def unpublish; end
  def archive; end
end
```

## 3. Keep controllers to three jobs: authenticate, call model, respond

If a controller action has domain conditionals or multi-step orchestration, extract to a model method, form object, or service object.

```ruby
# GOOD: controller delegates everything
def create
  user = User.authenticate_by(email: params[:email], password: params[:password])
  if user
    start_new_session_for(user)  # defined in Authentication concern
    redirect_to after_authentication_url
  else
    redirect_to new_session_path, alert: "Invalid email or password."
  end
end
```

```ruby
# BAD: controller manages session internals inline
def create
  user = User.find_by(email: params[:email])
  if user && user.authenticate(params[:password])
    session_record = user.sessions.create!
    cookies.signed.permanent[:session_id] = { value: session_record.id, httponly: true }
    Current.session = session_record
    redirect_to session.delete(:return_to_url) || root_path
  end
end
```

## 4. Use service objects only when an operation spans multiple models or external APIs

| Use a service object when | Keep it on the model when |
|---|---|
| Operation touches 2+ models | Single model can do it with own data |
| External API call involved | Simple validation or state change |
| Logic belongs to no single model | Single ActiveRecord call suffices |
| Model method would need 3+ collaborators | No external dependencies needed |

**Service object convention:** namespace under domain, single `call` method, `initialize` receives dependencies.

```ruby
# GOOD: service for multi-model + Stripe API
class Subscriptions::Create
  def initialize(account:, plan:, payment_token:)
    @account, @plan, @payment_token = account, plan, payment_token
  end

  def call
    customer = Stripe::Customer.create(source: @payment_token)
    @account.update!(stripe_customer_id: customer.id, subscription_status: "active")
  end
end
```

```ruby
# BAD: service wrapping a single model call
class Users::UpdateProfile
  def initialize(user:, params:) = (@user, @params = user, params)
  def call = @user.update!(@params)
end
# Just do @user.update!(user_params) in the controller.
```

## 5. Use dependency injection only in services with external APIs

Pass API clients as constructor defaults. Never use DI in models or controllers -- just call the dependency directly.

```ruby
# GOOD                                          # BAD
class Reports::Generate                         # class User < ApplicationRecord
  def initialize(account:, client: Ai::Client.new) #   def initialize(attrs = {}, mailer: UserMailer)
    @account, @client = account, client         #     super(attrs); @mailer = mailer
  end                                           #   end
  def call = @client.chat(prompt: build_prompt) # end
end
```

## 6. Use form objects for multi-model forms

Use `ActiveModel::Model` when a form spans multiple models or needs distinct validation.

```ruby
# GOOD: form object with transaction
class RegistrationForm
  include ActiveModel::Model
  attr_accessor :email, :password, :password_confirmation, :company_name
  validates :email, :password, :company_name, presence: true

  def save
    return false unless valid?
    ActiveRecord::Base.transaction do
      account = Account.create!(name: company_name)
      User.create!(email: email, password: password, account: account, role: :admin)
    end
  end
end
```

```ruby
# BAD: multi-model logic in controller with errors split across objects
def create
  account = Account.new(name: params[:company_name])
  user = User.new(email: params[:email], password: params[:password], account: account)
  if account.valid? && user.valid?
    ActiveRecord::Base.transaction { account.save!; user.save! }
  else
    render :new  # errors on two different objects -- messy
  end
end
```

## 7. Prefer composition over inheritance

Use concerns and delegation. Inheritance only for genuine is-a relationships (max 3 levels). Services depend on models; models never depend on services.

---

## Checklist

- [ ] Business logic on models, not controllers
- [ ] Every action modeled as a RESTful resource
- [ ] Controllers only authenticate, call model, respond
- [ ] Service objects only for multi-model or external API operations
- [ ] DI only in services with external collaborators
- [ ] Multi-model forms use `ActiveModel::Model`
- [ ] Composition over inheritance; max 3 levels
- [ ] Services depend on models, never the reverse
