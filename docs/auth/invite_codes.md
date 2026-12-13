---
title: Invite Codes
description: Single-use invite-code gate on the email/password registration flow with admin CRUD management
category: application
applies_to: [rails, authentication, registration, invite-codes, admin]
last_updated: 2026-12-13
---

# Invite Codes

> **Template note:** invite gating is OFF by default, and during the beta all
> public sign-up is closed. Two flags in `config/initializers/registrations.rb`
> control the registration surface: `registrations_open` (master switch, shipped
> `false` — the form shows a coming-soon page, registration POSTs redirect to
> sign-in and the OAuth new-account path is closed; the homepage collects beta
> early-access emails instead) and `registrations_invite_only` (true requires a
> single-use code on the email/password form). Admins can still generate and
> manage codes at `/admin/invite_codes`. The doc below describes behavior when
> `registrations_open` and invite-only are both enabled.

Single-use invite codes gate the email/password registration flow. A visitor without a valid, unconsumed, unexpired code cannot create an account through `RegistrationsController`. Admins generate and manage codes via a full CRUD UI at `/admin/invite_codes`.

## Scope

**Gated:** `POST /registration` via `RegistrationsController#create`.

**NOT gated in v1:**
- OAuth first-time signup (`OmniauthSessionsController#create`) — when `registrations_open` is true, a first-time Google/LinkedIn login creates an account without an invite code. With the shipped default (`false`) it creates nothing. See [Deferred](#deferred) below.
- Magic-link login — magic links confirm an existing user; they do not create accounts, so the gate does not apply.

When `registrations_open` and `registrations_invite_only` are both true and the table is empty, no one can register via email/password.

## Architecture

```
Registration request
  │
  ▼
RegistrationsController#create
  │
  ▼
RegistrationForm.new(form_params)       # first form object in the repo
  │
  ▼
RegistrationForm#save   (transaction)
  ├── lookup  InviteCode.find_by(code: invite_code)
  ├── check   redeemable? → reject uniformly if not
  ├── create  User.create_with_account(...)      # Account auto-built by User callback
  ├── redeem  InviteCode#redeem!(user:)          # atomic; single-use guaranteed
  └── commit / rollback
  │
  ▼
start_new_session_for(@form.user)
```

## Key Files

| File | Responsibility |
|------|----------------|
| `app/models/invite_code.rb` | Model with `has_secure_token :code`, integer status enum, predicates, atomic `redeem!` |
| `app/forms/registration_form.rb` | Form object — atomic account + user + code redemption in one transaction |
| `app/controllers/registrations_controller.rb` | Thin controller; delegates to form; `:unprocessable_content` on failure |
| `app/views/registrations/new.html.erb` | Public form with invite-code field (monospace, `autocomplete="off"`) |
| `app/controllers/admin/invite_codes_controller.rb` | Admin CRUD (7 actions) |
| `app/views/admin/invite_codes/*.html.erb` | Admin views — index, show, new, edit, form, filters |
| `db/migrate/20260424182316_create_invite_codes.rb` | Schema migration |
| `config/routes.rb` | `resources :invite_codes` in the admin namespace |

## Model

`InviteCode` stores:

| Column | Type | Purpose |
|---|---|---|
| `code` | string, not null, unique | Plaintext URL-safe base64 token (24 chars). Never hashed — see [Storage rationale](#storage-rationale). |
| `label` | string, nullable | Human-readable admin note (e.g., "for Josh"). Never shown to the user. |
| `expires_at` | datetime, nullable | Optional expiration. `nil` = never expires. |
| `used_at` | datetime, nullable | Set at redemption time. `nil` = unconsumed. |
| `used_by_user_id` | bigint, nullable FK | Audit trail — who redeemed it. |
| `created_by_user_id` | bigint, not null FK | Which admin generated it. |
| `status` | integer enum | `active: 0`, `consumed: 1`. |

Predicates:

- `spent?` — `used_at.present?`
- `expired?` — `expires_at&.past?`
- `redeemable?` — `active? && !spent? && !expired?`
- `display_status` — returns `"expired"` when `active && expires_at.past?`; otherwise the real status. Used for the admin badge only.

## Redemption Mechanism

`InviteCode#redeem!(user:)` uses a conditional `UPDATE`:

```ruby
updated = self.class.where(id: id, used_at: nil).update_all(
  used_at: now, used_by_user_id: user.id,
  status: self.class.statuses[:consumed], updated_at: now
)
updated == 1  # true for the winner, false for everyone else
```

Two concurrent registrations submitting the same code both call `redeem!`. Postgres serializes the updates, and exactly one finds a row where `used_at IS NULL`. The losing transaction rolls back via `ActiveRecord::Rollback` and returns `"is invalid or has already been used"` to the user.

This is explicitly not `with_lock` — row locking is heavier and unnecessary when the single-row predicate already provides the exclusion guarantee.

## Storage Rationale

Codes are stored **plaintext with a unique index**, not hashed with bcrypt.

- Redemption requires **lookup** (`InviteCode.find_by(code: invite_code)`), not verification. BCrypt's salt-per-hash design makes that impossible — the same code would hash to different digests on each call.
- The invite code is a shared secret between admin and invitee, distributed deliberately (email, Slack, etc.). It is not a user-chosen secret like a password.
- The plaintext approach matches Rails' `has_secure_token`, which is the framework-standard way to handle this shape of token.

Cost of plaintext: an attacker with read access to the `invite_codes` table can redeem any active code. The mitigation is admin-only access to the table — no other surface exposes the code outside of the admin UI and the single invitee who already has it.

## Admin UI

Under `/admin/invite_codes` (gated by `Admin::BaseController#authenticate_admin!` — `Current.true_user&.admin?`).

- **Index:** search (by code or label), filter (by status, by created-at date range), sort (by id, code, status, created_at), paginate (20/page). Full code visible inline with a copy button. Status badge shows `active`, `consumed`, or derived `expired`.
- **Show:** full code in a prominent mono block with copy button, label, status, expires_at, created_at, created_by_user link. Consumption card shows `used_at` and `used_by_user` when spent.
- **New:** admin sets `label` and optional `expires_at`. The `code` is generated automatically on save.
- **Edit:** admin can change `label` and `expires_at`. Edit is hidden on spent codes — once consumed, metadata is frozen.
- **Destroy:** removes the row. The underlying user (if any) is not affected because `used_by_user_id` is `ON DELETE NO ACTION`; deletion of a spent code loses its audit trail.

No show-once ceremony. The full code is visible to admins at all times — admins are trusted; the invitee is the audience that must not see anyone else's code.

## Validation

- **`expires_at` must be in the future on `create`** — an admin cannot create a pre-expired code. This validation is skipped on `update` so a code can expire (or be extended) after creation.
- **`label` is limited to 120 characters** — enough for a short note, not for prose.

## Deferred

### OAuth gate

`OmniauthSessionsController#create` still bypasses the invite-code check. When `registrations_open` is true, a first-time Google or LinkedIn login creates an account without a code; while it is false (the shipped beta default) new OAuth identities are refused.

If and when OAuth gating is required:

1. Stash `invite_code` in `session[:pending_invite_code]` on the signup page before the OAuth redirect.
2. In the callback, when creating a new `User`, read the session value, verify `redeemable?`, redeem inside the same transaction, and clear the session key.
3. Error UX: if no code is in session, redirect back to signup with an inline error.

This is a complete second feature's worth of work (new session handling, new error paths, new tests) and is tracked in the plan's "Deferred to Follow-Up Work".

### Email invite flow

Admins currently distribute codes by hand (email, Slack). A "send invite to email@address" flow that generates and delivers the code via `ActionMailer` is a distinct product decision.

### Rate limiting

`POST /registration` has only the controller's general limit (10 per IP per 15 minutes), nothing specific to the invite code. Brute-forcing a 24-character URL-safe base64 token would require ~2^144 attempts — not a practical attack vector. If telemetry shows suspicious activity, add a Rack::Attack rule.

### Revocation audit trail

Deleting an invite code removes the row entirely. If the product needs a "revoked" status distinct from "deleted" (e.g., to preserve the audit trail), add a `revoked_at` column and update `redeemable?` accordingly.

## Rules

- **Always** use `RegistrationForm` for email/password signup. Don't bypass it by calling `User.create_with_account` directly from a controller.
- **Never** display a raw code outside of the admin UI and the single user who is about to redeem it.
- **Never** permit `:code` or `:status` through admin params. The code is generated; the status is a lifecycle side effect.
- **Always** check `redeemable?` before calling `redeem!` for UX messaging, but rely on `redeem!`'s return value for the atomic guarantee under race.
- **Always** surface a uniform error message for invalid/expired/spent codes — no existence disclosure.
