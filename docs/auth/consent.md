---
title: User Consent System
description: UserConsent model for tracking user agreement to terms of use and privacy policy
category: application
applies_to: [rails, consent, compliance, registration]
last_updated: 2026-03-17
---

# User Consent System

## Overview

User consent (terms of use, privacy policy) is tracked via the `UserConsent` model rather than timestamp columns on the users table. This approach provides:

- **Audit trail**: Each consent event records IP address, URL, and user agent
- **Versioning ready**: New consent types can be added by extending the enum
- **Re-consent support**: Users can be asked to re-accept updated terms (check `latest_consent` date vs. terms update date)

## Data Model

```
UserConsent
  ├── belongs_to :user
  ├── consent_type: terms_of_use(0) | privacy_policy(1)
  ├── status: accepted(0) | rejected(1)
  ├── ip_address (string, nullable)
  ├── url (string, nullable)
  ├── user_agent (string, nullable)
  └── timestamps
```

## Key Files

| File | Purpose |
|------|---------|
| `app/models/user_consent.rb` | Model with enums, scopes, validations |
| `app/models/user.rb` | Consent helper methods (`accept_consent`, `consent_accepted?`, etc.) |
| `app/controllers/registrations_controller.rb` | Records consent at registration |
| `db/migrate/*_create_user_consents.rb` | Migration |
| `spec/models/user_consent_spec.rb` | Model specs |

## Usage

### Recording consent at registration

Consent is automatically recorded when a user registers:

```ruby
# In RegistrationsController#create
@user.accept_consent(:registration, request: request)
```

This creates two `UserConsent` records (one for `terms_of_use`, one for `privacy_policy`) with the request's IP, URL, and user agent.

### Recording consent programmatically

```ruby
# Record all registration consents (terms + privacy)
user.accept_consent(:registration, request: request)

# Record a single consent type
user.accept_consent(:terms_of_use, request: request)

# Without request context (e.g., in seeds or background jobs)
user.accept_consent(:registration)
```

### Checking consent

```ruby
user.consent_accepted?(:terms_of_use)       # => true/false
user.consent_accepted?(:privacy_policy)      # => true/false
user.registration_consents_accepted?          # => true if BOTH accepted
user.latest_consent(:terms_of_use)           # => UserConsent or nil
```

## Adding New Consent Types

1. Add the new type to the `consent_type` enum in `UserConsent`:
   ```ruby
   enum :consent_type, { terms_of_use: 0, privacy_policy: 1, marketing_emails: 2 }
   ```
2. If it should be required at registration, add it to `REGISTRATION_CONSENT_TYPES`:
   ```ruby
   REGISTRATION_CONSENT_TYPES = %i[terms_of_use privacy_policy marketing_emails].freeze
   ```

## Rules

- **Always use `accept_consent` on the User model** -- don't create `UserConsent` records directly
- **Pass `request:` when available** -- the audit trail fields are valuable for compliance
- **Seeds are idempotent** -- `accept_consent` is guarded by `unless registration_consents_accepted?`
- **Don't delete consent records** -- they are an audit trail. Use `status: :rejected` to record revocation.
