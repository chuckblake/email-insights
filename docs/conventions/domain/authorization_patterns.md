---
title: Authorization Patterns
description: Correct HTTP semantics for authorization -- 403 vs 404, UnauthorizedAccessError, scoped queries
category: convention
applies_to: [authorization, controllers, security, error-handling]
last_updated: 2026-04-01
---

# Authorization Patterns

## The antipattern: RecordNotFound for authorization

Controllers sometimes raise `ActiveRecord::RecordNotFound` when a user does not have permission to access a resource:

```ruby
# WRONG -- semantic mismatch
def set_document
  @document = Document.find(params[:id])
  raise ActiveRecord::RecordNotFound unless @document.accessible_by?(current_user)
end
```

This conflates two different situations:

| Exception | Meaning | HTTP Status |
|-----------|---------|-------------|
| `RecordNotFound` | "This record does not exist in the database" | 404 |
| Authorization failure | "This record exists but you cannot access it" | 403 or redirect |

### Why it matters

**Security:** Using 404 for both "does not exist" and "you cannot access this" prevents information disclosure about record existence. That sounds good in theory, but it forces the wrong UX path -- users see a dead-end 404 page instead of a helpful redirect to log in or a flash message explaining they lack access.

**UX:** Users clicking protected links from emails see a 404 page instead of a login page. After logging in, they are not redirected back to where they were trying to go. The experience feels broken.

**Debugging:** When every authorization failure looks like a missing record in logs, you cannot distinguish real 404s from access control issues.

## The correct pattern: scoped queries

For most cases, let ActiveRecord handle authorization through scoped queries. When a user requests a resource outside their scope, AR raises `RecordNotFound` naturally -- and that is correct because from the user's perspective, the record genuinely does not exist in their world.

```ruby
# GOOD -- AR scoping IS the authorization policy
def set_document
  @document = current_account.documents.find(params[:id])
  # If document isn't in account's scope, AR raises RecordNotFound -- correct behavior
end

# GOOD -- account-wide access
def set_document
  @document = accessible_documents.find(params[:id])
end

def accessible_documents
  current_user.account&.documents || current_user.documents
end
```

This is the preferred pattern for the vast majority of controllers. The scoped query means you never need an explicit authorization check.

## The correct pattern: UnauthorizedAccessError for special cases

When scoped queries are not sufficient -- for example, controllers that support anonymous users with session tokens, or resources with complex visibility rules -- use a custom exception:

### 1. Define the exception

```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::Base
  class UnauthorizedAccessError < StandardError; end
end
```

### 2. Add global rescue handlers

```ruby
class ApplicationController < ActionController::Base
  rescue_from ActiveRecord::RecordNotFound, with: :handle_not_found
  rescue_from UnauthorizedAccessError, with: :handle_unauthorized

  private

  def handle_not_found
    if current_user
      redirect_from_turbo_frame root_path, alert: "Resource not found"
    else
      raise ActiveRecord::RecordNotFound # Re-raise for standard 404 on public pages
    end
  end

  def handle_unauthorized
    if current_user
      redirect_from_turbo_frame root_path, alert: "Resource not found"
    else
      request_authentication # Redirect to login, then back after auth
    end
  end
end
```

Both handlers show the same "Resource not found" message to prevent information disclosure about whether resources exist. The difference is in behavior: `handle_unauthorized` redirects anonymous users to login (with redirect-back), while `handle_not_found` shows a 404.

### 3. Raise UnauthorizedAccessError explicitly

```ruby
# For controllers with session-token-based anonymous access
def set_document
  @document = Document.find(params[:id])

  raise UnauthorizedAccessError unless @document.accessible_by?(
    user: current_user,
    session_token: session[:document_token]
  )
end
```

### 4. Handle Turbo Frame requests

Authorization failures inside Turbo Frames need special handling to avoid "Content missing" errors:

```ruby
def redirect_from_turbo_frame(url, notice: nil, alert: nil)
  flash[:notice] = notice if notice
  flash[:alert] = alert if alert

  if turbo_frame_request?
    render turbo_stream: helpers.turbo_stream_action_tag(:redirect_to, url: url)
  else
    redirect_to url
  end
end
```

## When 404 IS correct vs when 403 is correct

**Use 404 (RecordNotFound) when:**
- The scoped query genuinely returns no result (`current_account.documents.find(id)`)
- A public page references a resource that does not exist (blog post, public profile)
- You intentionally want to hide the existence of a resource from unauthorized users

**Use 403 / redirect (UnauthorizedAccessError) when:**
- The user explicitly lacks permission and you want to help them get access (redirect to login)
- The controller supports multiple authentication methods (logged in user, session token, API key)
- You need to distinguish "you need to log in" from "this does not exist" in your UX

## Staff vs role — two different axes

Operator access and product meaning are separate columns on `users`. Never
use one to answer the other's question:

| Question | Check | Examples |
|----------|-------|----------|
| "Can this person operate the app?" | `staff?` (boolean) | `AdminConstraint`, `Admin::BaseController#authenticate_admin!`, impersonation, anonymous-mode browsing, paywall/subscription bypasses, "Admin" nav links |
| "What is this user in the product?" | `role` enum (`user`, `admin`) | `User.authors` (blog authors are role-admins), role badges in admin UI |

```ruby
# GOOD — staff gates the operator surface
def authenticate_admin!
  redirect_to root_path, alert: "Not authorized." unless Current.true_user&.staff?
end

# GOOD — role expresses product semantics
scope :authors, -> { admin }

# BAD — role used as an access gate (a product-admin is not an operator)
redirect_to root_path unless Current.true_user&.admin?
```

Rules:

- New admin/operator features check `staff?`, never `role`
- Only staff can grant or revoke staff; a staff user cannot change their own staff bit (see `Admin::UsersController#user_params`)
- The seeded dev/test admin is `role: :admin` AND `staff: true`

## Admin impersonation

Use `current_user` (not `Current.user` directly) in authorization checks because `current_user` respects:
- Admin impersonation: admin sees what the impersonated user would see
- Admin anonymous mode: admin testing as a fresh user is treated as logged out

```ruby
# Controller helper -- USE THIS for authorization
def current_user
  return nil if admin_anonymous_mode?

  Current.user
end
```

## Prevention

1. **Code review:** Look for explicit `raise ActiveRecord::RecordNotFound` in controllers -- it almost always means someone is using 404 for authorization
2. **Convention:** Default to scoped queries. Only reach for `UnauthorizedAccessError` when scoped queries cannot express the access rule
3. **Naming:** Use `set_*` for `before_action` callbacks (not `find_*`) -- Rails convention
