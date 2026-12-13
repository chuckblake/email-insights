---
title: Authentication
description: Custom auth system with bcrypt passwords, database-backed sessions, magic links, OAuth, and admin impersonation
category: application
applies_to: [rails, authentication, sessions, oauth, magic-links]
last_updated: 2026-03-13
---

# Authentication

Custom authentication using `has_secure_password` (bcrypt), database-backed sessions, magic links, and OmniAuth (Google/LinkedIn).

## Architecture

```
User (has_secure_password)
  ├── has_many :sessions          # Database-backed, cookie-referenced
  └── has_many :connected_services # OAuth provider links

Session
  ├── belongs_to :user
  └── tracks ip_address, user_agent

Current (ActiveSupport::CurrentAttributes)
  ├── session          # Active Session record
  ├── impersonated_user # Set during admin impersonation
  ├── ip_address        # Populated by CurrentRequest concern
  ├── user_agent        #   "
  ├── request_id        #   "
  ├── referrer          #   "
  └── user → impersonated_user || session.user
```

Request-derived attributes (`ip_address`, `user_agent`, `request_id`,
`referrer`) are populated on every request by the `CurrentRequest` concern
(`app/controllers/concerns/current_request.rb`), included in
`ApplicationController`.

## Key Files

| File | Purpose |
|------|---------|
| `app/controllers/concerns/authentication.rb` | Core concern — `require_authentication`, session management, impersonation |
| `app/controllers/sessions_controller.rb` | Login (password + magic link), logout |
| `app/controllers/passwords_controller.rb` | Password reset flow |
| `app/controllers/registrations_controller.rb` | Account creation when `registrations_open` is true (ships `false` for the beta: coming-soon page, POSTs redirect to sign-in) |
| `app/controllers/beta_signups_controller.rb` | Anonymous early-access email, survey and conversation preference. The token grants no sign-in or report access. |
| `app/controllers/omniauth_sessions_controller.rb` | OAuth callback handling |
| `app/models/user.rb` | `has_secure_password`, token generation, roles |
| `app/models/session.rb` | Database session with IP/user-agent tracking |
| `app/models/current.rb` | Request-scoped current user/session |
| `app/models/connected_service.rb` | OAuth provider link (provider + uid) |
| `config/initializers/omniauth.rb` | Google OAuth2, LinkedIn OpenID, dev provider |

## Authentication Concern

Included in `ApplicationController`. Provides:

- **`require_authentication`** — `before_action` that checks for valid session cookie, redirects to login if missing
- **`allow_unauthenticated_access`** — Class method to skip auth for specific actions
- **`require_unauthenticated_access`** — Class method for signed-out-only pages (sign in, sign up, password reset request): skips auth AND redirects signed-in users to the homepage
- **`rate_limit_exceeded`** — Shared handler for Rails' `rate_limit` macro (HTML: redirect back with alert; JSON: 429)
- **`start_new_session_for(user)`** — Creates `Session` record, sets signed permanent cookie
- **`terminate_session`** — Destroys session record, clears cookie, stops impersonation
- **`current_user`** / **`logged_in?`** — Helper methods available in views
- **`impersonate(user)`** / **`stop_impersonating`** — Admin impersonation via `session[:impersonated_user_id]`
- **`auto_login_admin_in_dev_mode`** — Auto-login as the first staff user when `ADMIN_DEV_MODE=true` in development

## Login Methods

### 1. Password Login

Standard email + password via `SessionsController#create`. Uses `User#authenticate` from `has_secure_password`.

### 2. Magic Link

1. User submits email to `SessionsController#send_magic_link`
2. `MagicLinkMailer` sends email with token URL (expires in 15 minutes)
3. User clicks link → `SessionsController#magic_login`
4. Token verified via `User.find_by_token_for(:magic_link, token)`
5. Unconfirmed users get confirmed automatically on first magic link login
6. Logging in creates a `Session`, which invalidates the token — links are effectively single-use

### 3. OAuth (Google / LinkedIn)

1. User clicks OAuth button → POST to `/auth/:provider`
2. OmniAuth middleware handles redirect to provider
3. Callback hits `OmniauthSessionsController#create`
4. Three paths:
   - **Existing connected service** → log in as linked user
   - **Existing user (by email)** → link provider, log in
   - **New user** → only when `registrations_open` is true: create account + user + connected service, log in. With the shipped default (`false`) the callback redirects to sign-in and creates nothing.

Providers configured in `config/initializers/omniauth.rb`:
- Google OAuth2 (scope: email, profile)
- LinkedIn OpenID (scope: openid, profile, email)
- Developer provider (dev only, for testing)

## Password Reset

1. User submits email to `PasswordsController#create`
2. `PasswordsMailer` sends reset link (token expires in 4 hours)
3. User clicks link → `PasswordsController#edit` validates token
4. User submits new password → `PasswordsController#update`
5. All other sessions destroyed after password change

## Token System

Uses Rails `generates_token_for`:

| Token | Expires | Invalidated By |
|-------|---------|----------------|
| `:magic_link` | 15 minutes | a newer session being created (single-use login links) |
| `:confirmation` | 24 hours | `confirmed_at` changing |
| `:password_reset` | 4 hours | `password_salt` changing |

## Rate Limiting

Authentication endpoints use Rails' built-in `rate_limit` (per IP, backed by
the app cache store), all sharing the `rate_limit_exceeded` handler from the
`Authentication` concern:

| Endpoint | Limit |
|----------|-------|
| `SessionsController#create` | 10 / 3 minutes |
| `SessionsController#send_magic_link` | 10 / 15 minutes |
| `RegistrationsController#create` | 10 / 15 minutes |
| `PasswordsController#create` | 10 / 15 minutes |

`BetaSignupsController#create` also limits 10 POSTs per IP per minute, but uses
its own handler: it re-renders the early-access form with HTTP 429 instead of
redirecting.

## User Roles and Staff Access

Two separate axes — never conflate them:

**`users.role` (enum)** — product meaning only. It grants NO access to
operator surfaces:

| Role | Value | Purpose |
|------|-------|---------|
| `user` | 1 | Standard (default) |
| `admin` | 2 | Product-level admin semantics (e.g. blog authors via `User.authors`) |

(Value `0` was a never-assigned `guest` role, removed; integer values stay stable.)

**`users.staff` (boolean)** — operator access. `staff?` gates every staff
surface:

- Admin panel (`Admin::BaseController#authenticate_admin!`)
- Engine mounts behind `AdminConstraint` in `config/routes.rb` (`/jobs`, `/railspress`)
- Impersonation and admin anonymous-mode browsing
- Paywall/subscription bypasses (`RequiresPaidAccess`, `SubscriptionAuthorization`)
- The floating admin context menu (`show_admin_menu?`) and "Admin" nav links

The seeded dev/test admin (`admin@example.com`) is both `role: :admin` and
`staff: true`. When creating operators in production, set `staff: true` —
assigning `role: :admin` alone grants nothing operational.

## Session Storage

Sessions are database-backed (`sessions` table), not cookie-stored. The cookie only holds a signed session ID. Each session tracks:
- `ip_address` — captured from `Current.ip_address` on creation
- `user_agent` — captured from `Current.user_agent` on creation

## Admin Impersonation

Staff can impersonate users via `Admin::ImpersonationsController` (gated by
`staff?`, like all admin surfaces):
1. `impersonate(user)` sets `session[:impersonated_user_id]`
2. `Current.user` returns the impersonated user
3. `Current.true_user` always returns the real staff user
4. `impersonating?` helper available in views for showing impersonation banner
5. `stop_impersonating` clears the impersonation

## Routes

```ruby
resource :session do
  collection do
    post :send_magic_link
    get :magic_login
  end
end
resource :registration, only: [:new, :create] do
  post :start
end
resources :passwords, param: :token
resources :beta_signups, only: :create, param: :token do
  member do
    get :survey
    post :survey, action: :submit_survey
    post :conversation
  end
end
get "auth/:provider/callback", to: "omniauth_sessions#create"
get "auth/failure", to: "omniauth_sessions#failure"
```

Registration routes stay mounted while sign-up is closed; the controller
answers them with the coming-soon page (GET) or a redirect to sign-in (POST).

## Rules

- **Always use `allow_unauthenticated_access`** for public pages — never remove the `require_authentication` before_action
- **Never store sessions in cookies** — always use the database-backed Session model
- **Use `Current.user`** to get the effective user (respects impersonation)
- **Use `Current.true_user`** when you need the real logged-in user (e.g., audit logs)
- **Never call `User.find_by_token_for` without handling nil** — tokens expire
- **Always use `.deliver_later`** for auth emails — never block the request
