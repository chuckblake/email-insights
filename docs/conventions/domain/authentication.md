# Authentication Conventions


## Architecture at a glance

Custom auth on Rails built-ins. No Devise, no Warden. Three login methods: password, magic link, OAuth.

| File | Responsibility |
|------|---------------|
| `Authentication` concern | `current_user`, `start_new_session_for`, `require_authentication` |
| `SessionsController` | Password login + magic link send/verify |
| `OmniauthSessionsController` | Google/LinkedIn OAuth callback |
| `PasswordsController` | Password reset flow |
| `Session` model | DB-backed session records (IP, user agent tracking) |
| `ConnectedService` model | OAuth provider links (provider + uid) |
| `CurrentRequest` concern | Populates request-derived `Current` attributes each request |
| `Current` | Thread-safe: `session`, `user`, `impersonated_user`, `ip_address`, `user_agent`, `request_id`, `referrer` |

## Always route every login path through `start_new_session_for`

Password, magic link, and OAuth all must call this single method. It creates a `Session` record and sets the signed cookie.

```ruby
# Good -- single session creation path
def start_new_session_for(user)
  session_record = user.sessions.create!
  Current.session = session_record
  cookies.signed.permanent[:session_id] = {
    value: session_record.id,
    httponly: true,
    same_site: :lax
  }
end
```

## Use `allow_unauthenticated_access` for public controllers -- never `skip_before_action`

`ApplicationController` calls `resume_session` on every request so `current_user` is available everywhere. `require_authentication` redirects unauthenticated users. Opt out with the dedicated method.

```ruby
# Good
class SessionsController < ApplicationController
  allow_unauthenticated_access
  # ...
end

# Bad
class SessionsController < ApplicationController
  skip_before_action :require_authentication
end
```

For pages that only make sense when signed out (sign in, sign up, password
reset request), use `require_unauthenticated_access` — it skips the auth
requirement AND redirects already-signed-in users to the homepage.

```ruby
# Good -- signed-out-only pages
class RegistrationsController < ApplicationController
  require_unauthenticated_access
end

# Good -- mix with allow_unauthenticated_access for the remaining actions
class PasswordsController < ApplicationController
  allow_unauthenticated_access only: [:edit, :update]
  require_unauthenticated_access only: [:new, :create]
end
```

## Rate limit every credential-accepting endpoint

Use Rails' built-in `rate_limit` (per IP, backed by the app cache store) with
the shared `rate_limit_exceeded` handler from the `Authentication` concern
(HTML: redirect back with an alert; JSON: 429). When a controller declares
more than one limit, give each an explicit `name:` so they don't share a
counter.

```ruby
# Good
class SessionsController < ApplicationController
  rate_limit to: 10, within: 3.minutes, only: :create, with: :rate_limit_exceeded, name: "sign_in"
  rate_limit to: 10, within: 15.minutes, only: :send_magic_link, with: :rate_limit_exceeded, name: "magic_link"
end

# Bad -- unlimited password guessing
class SessionsController < ApplicationController
  def create
    user&.authenticate(params[:password])
  end
end
```

## Always return ambiguous messages for email lookups

Never reveal whether an email exists in the system.

```ruby
# Good -- send conditionally, respond unconditionally
MagicLinkMailer.login_link(user).deliver_later if user
redirect_to new_session_path, notice: "If that email exists, we sent a login link."

# Bad -- reveals email existence
redirect_to new_session_path, alert: "Email not found."
```

## Use `generates_token_for` for magic links and password resets

Rails built-in token generation with automatic expiry. No custom token columns needed.

Login tokens must be short-lived and single-use: key the payload to something
that changes when the link is used (logging in creates a session).

```ruby
# In User model
generates_token_for :magic_link, expires_in: 15.minutes do
  sessions.maximum(:created_at)&.to_i  # invalidated once the user signs in
end
generates_token_for :password_reset, expires_in: 4.hours  # keyed to password_digest

# In controller
def magic_login
  user = User.find_by_token_for(:magic_link, params[:token])
  if user
    user.confirm! if user.unconfirmed?
    start_new_session_for(user)
    redirect_to after_authentication_url
  else
    redirect_to new_session_path, alert: "Invalid or expired link."
  end
end
```

## Destroy other sessions on password change

Force re-authentication on all other devices when the password changes.

```ruby
def update
  @user = User.find_by_token_for(:password_reset, params[:token])
  if @user&.update(password_params)
    @user.sessions.where.not(id: Current.session&.id).destroy_all
    start_new_session_for(@user)
    redirect_to root_path, notice: "Password updated successfully."
  end
end
```

## OAuth: create accounts only while registrations are open; always link `ConnectedService`

If no `ConnectedService` matches, look up by email and link the provider to that user. If no user exists and `registrations_open` is true, create one with a random password and `confirmed_at: Time.current`. While registrations are closed (the shipped beta default), refuse the new identity: redirect to sign-in and create nothing, so OAuth is never a sign-up backdoor.

```ruby
def create
  auth = request.env["omniauth.auth"]
  service = ConnectedService.find_by(provider: auth.provider, uid: auth.uid)

  if service
    start_new_session_for(service.user)
  else
    user = User.find_by(email_address: auth.info.email)
    if user.nil?
      return redirect_to new_session_path, alert: "..." unless Rails.application.config.registrations_open

      user = User.create_with_account(
        email_address: auth.info.email,
        password: SecureRandom.hex(32),
        confirmed_at: Time.current
      )
    end
    user.connected_services.create!(provider: auth.provider, uid: auth.uid, data: auth.info.to_h)
    start_new_session_for(user)
  end
end
```

## Implement impersonation via `Current`, not by switching sessions

Store `impersonated_user_id` in the Rails session. `Current.user` transparently returns the impersonated user; `Current.true_user` always returns the staff user. Impersonation lives in the admin namespace, so it is gated by `staff?` like every other operator surface.

```ruby
# Good -- preserves admin session
def impersonate(user)
  Current.impersonated_user = user
  session[:impersonated_user_id] = user.id
end

# In Current model
def user
  impersonated_user || true_user
end

# Bad -- loses the admin's session entirely
def impersonate(user)
  terminate_session
  start_new_session_for(user)
end
```

## Use anonymous mode for admin preview — never create a fake user

Staff can browse the app as an unauthenticated visitor via anonymous mode. This sets a session flag; `require_authentication` redirects to login while the admin panel remains accessible via `Current.true_user`.

```ruby
# Good -- session flag + staff check (staff? gates operator surfaces; the
# role enum carries product meaning only)
def admin_anonymous_mode?
  session[:admin_anonymous_mode] && Current.true_user&.staff?
end

# Good -- clears impersonation before entering anonymous mode
def enter_admin_anonymous_mode
  stop_impersonating
  session[:admin_anonymous_mode] = true
end
```

Anonymous mode and impersonation are mutually exclusive. Entering one clears the other.

## Never store auth state in the Rails session

The only values allowed in the Rails session hash are `impersonated_user_id`, `admin_anonymous_mode`, and `return_to_url`. All other auth state lives in the `Session` model record or `Current` attributes.

---

## Checklist

- [ ] All login paths call `start_new_session_for` (password, magic link, OAuth)
- [ ] Public controllers use `allow_unauthenticated_access`, not `skip_before_action`
- [ ] Signed-out-only pages (sign in/up, reset request) use `require_unauthenticated_access`
- [ ] Credential-accepting endpoints declare `rate_limit ... with: :rate_limit_exceeded`
- [ ] Email lookup responses are ambiguous ("If that email exists...")
- [ ] Tokens use `generates_token_for` with appropriate expiry; login links are short-lived and single-use
- [ ] Password change destroys all other sessions
- [ ] OAuth creates user + account (with `confirmed_at`) only while `registrations_open` is true; otherwise new identities are refused
- [ ] Impersonation uses `Current.impersonated_user`, not session switching
- [ ] Rails session stores only `impersonated_user_id` and `return_to_url`
