# Forms


## Use AppFormBuilder for new public-surface forms

`AppFormBuilder` (`app/form_builders/app_form_builder.rb`) is the default form
builder (`default_form_builder AppFormBuilder` in `ApplicationController`). It
is strictly additive — it never overrides FormBuilder built-ins, so existing
forms render byte-identical. It adds:

| Helper | Renders |
|--------|---------|
| `f.labeled_field(attr, as:, label:, hint:, **opts)` | label + field + inline validation errors + optional hint, in the standard settings styling |
| `f.labeled_select(attr, choices, options:, **html)` | same wrapper around a select |
| `f.submit_button(text)` | the app-standard primary submit button |

```erb
<%# GOOD — new public form using the builder %>
<%= form_with model: @user, url: settings_general_path, method: :patch, class: "space-y-6" do |f| %>
  <%= f.labeled_field :first_name, placeholder: "First name" %>
  <%= f.labeled_field :email_address, as: :email_field, hint: "We never share this." %>
  <%= f.submit_button "Save changes" %>
<% end %>
```

Rules:

- **New public-surface forms use the builder helpers.** Existing hand-written
  forms migrate opportunistically — when you touch one, convert it (exemplar:
  `app/views/settings/general/show.html.erb`).
- **Builder forms show field errors inline** (rendered by `labeled_field`);
  keep a top-of-form block only for `errors[:base]`. Legacy non-builder forms
  keep the top-of-form error summary described below.
- **Admin forms keep the BEM `.admin-form` pattern** below — the builder's
  Tailwind classes target the public surface.
- **Never override FormBuilder built-ins** (`text_field`, `select`, `submit`,
  ...) in `AppFormBuilder` — additive methods only, so opting in can never
  change an existing form.

## Use BEM classes for admin forms — inline Tailwind with theme tokens for public forms

Two distinct contexts. Never mix them.

| Context | Wrapper class | Input class | Error pattern |
|---------|--------------|-------------|---------------|
| **Admin** | `.admin-form` | `.admin-input`, `.admin-select`, `.admin-textarea` | `.admin-error` block |
| **Public** | `space-y-4` (inline) | `border border-input focus:border-primary` (inline) | `bg-destructive/10` div |

## Always wrap admin fields in `.admin-form__group`

```erb
<%# GOOD %>
<%= form_with model: [:admin, user], class: "admin-form" do |f| %>
  <div class="admin-form__group">
    <%= f.label :email_address, class: "admin-label" %>
    <%= f.email_field :email_address, class: "admin-input" %>
  </div>

  <div class="admin-form__group">
    <%= f.label :role, class: "admin-label" %>
    <%= f.select :role, User.roles.keys.map { |r| [r.humanize, r] }, {}, class: "admin-select" %>
  </div>

  <div class="admin-form__actions">
    <%= f.submit "Save User", class: "admin-button admin-button--primary admin-button--md" %>
    <%= link_to "Cancel", admin_users_path, class: "admin-button admin-button--secondary admin-button--md" %>
  </div>
<% end %>

<%# BAD — missing wrapper class, raw Tailwind on inputs %>
<%= form_with model: [:admin, user] do |f| %>
  <div class="mb-4">
    <%= f.label :email_address, class: "block text-sm font-medium text-gray-700" %>
    <%= f.email_field :email_address, class: "block w-full rounded-md border border-gray-300 px-3 py-2 text-sm" %>
  </div>
  <%= f.submit "Save", class: "bg-indigo-600 text-white px-4 py-2 rounded" %>
<% end %>
```

## Always display validation errors at the top of the form — never as flash messages

```erb
<%# GOOD — admin error block inside form_with %>
<% if user.errors.any? %>
  <div class="admin-error">
    <h3 class="admin-error__title">
      <%= pluralize(user.errors.count, "error") %> prohibited this user from being saved:
    </h3>
    <ul class="admin-error__list">
      <% user.errors.full_messages.each do |message| %>
        <li><%= message %></li>
      <% end %>
    </ul>
  </div>
<% end %>

<%# GOOD — public form errors %>
<% if @user.errors.any? %>
  <div class="bg-destructive/10 text-destructive p-3 rounded-md text-sm">
    <% @user.errors.full_messages.each do |msg| %><p><%= msg %></p><% end %>
  </div>
<% end %>
```

```ruby
# BAD — errors as flash instead of inline
def create
  if @user.save
    redirect_to admin_users_path
  else
    flash.now[:error] = @user.errors.full_messages.join(", ")
    render :new
  end
end
```

## Use `.admin-field-help` for help text below fields

```erb
<div class="admin-form__group">
  <%= f.label :account_id, "Account", class: "admin-label" %>
  <%= f.collection_select :account_id, Account.order(:name), :id, :name,
      { prompt: "Select an account" }, class: "admin-select" %>
  <p class="admin-field-help">Leave blank to auto-create an account</p>
</div>
```

## Use semantic theme tokens in public forms

```erb
<%= form_with model: @user, url: registration_path, class: "space-y-4" do |f| %>
  <div>
    <%= f.label :email_address, class: "block text-sm font-medium text-foreground" %>
    <%= f.email_field :email_address, required: true,
        class: "mt-1 block w-full rounded-md border border-input px-3 py-2 shadow-sm focus:border-primary focus:ring-primary" %>
  </div>
  <div>
    <%= f.submit "Create Account",
        class: "w-full bg-primary text-primary-foreground py-2 px-4 rounded-md hover:opacity-90 cursor-pointer" %>
  </div>
<% end %>
```

## Use form objects only for multi-model forms — never for simple single-model CRUD

| Situation | Approach |
|-----------|----------|
| Creates 2+ models in a transaction (registration: Account + User) | Form object |
| Validations span multiple models | Form object |
| Fields don't map 1:1 to model attributes | Form object |
| Simple single-model CRUD (admin user edit) | Use model directly |

```ruby
# GOOD — multi-model form object
class RegistrationForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :email, :string
  attribute :first_name, :string
  attribute :password, :string

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, presence: true, length: { minimum: 8 }

  attr_reader :account, :user  # Expose created records for controller

  def save
    return false unless valid?
    ActiveRecord::Base.transaction do
      @account = Account.create!(name: first_name)
      @user = @account.users.create!(email_address: email, password: password)
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    errors.add(:base, e.message)
    false
  end
end

# BAD — form object for simple single-model CRUD
class UserEditForm
  include ActiveModel::Model
  attribute :first_name, :string
  def save = @user.update(first_name: first_name)
end

# BAD — no transaction wrapping (orphan records on failure)
def save
  @account = Account.create!(name: full_name)
  @user = @account.users.create!(email_address: email, password: password) # fails = orphan account
end

# BAD — not exposing created records (controller can't use them)
def save
  ActiveRecord::Base.transaction do
    account = Account.create!(name: full_name)
    account.users.create!(email_address: email, password: password)
  end # controller can't access user for session creation
end
```

### Form object rules

1. Use `ActiveModel::Attributes` for typed attributes
2. Wrap multi-model persistence in `ActiveRecord::Base.transaction`
3. Expose created records via `attr_reader`
4. Return boolean from `save` (like ActiveRecord)
5. Works with `form_with model: @form` via `ActiveModel::Model`

## Checklist

- [ ] New public forms use `AppFormBuilder` helpers (`labeled_field`, `submit_button`)
- [ ] Admin forms use `.admin-form` wrapper with `.admin-form__group` per field
- [ ] Admin inputs use `.admin-input`, `.admin-select`, or `.admin-textarea`
- [ ] Action row uses `.admin-form__actions`
- [ ] Validation errors displayed inline at form top (not as flash)
- [ ] Public forms use theme tokens (`border-input`, `bg-primary`)
- [ ] Form objects used only for multi-model forms
- [ ] Form objects wrap persistence in transaction
- [ ] Form objects expose created records via `attr_reader`
