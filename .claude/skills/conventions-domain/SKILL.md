---
name: conventions:domain
description: >-
  Load domain conventions before writing code. Invoke when working with
  authentication, sessions, passwords, magic links, OmniAuth, multi-tenancy,
  account scoping, Current attributes, or route design. Triggers on: auth,
  session, login, sign in, password, magic link, omniauth, account scoping,
  tenant, Current, route, resource, namespace, scope.
---

# Domain Conventions

Load these conventions before working with auth, multi-tenancy, or routing.

## Before Writing Code

**Always re-read these docs now, even if you read them earlier in this session.** Long conversations compress earlier context — "already loaded" is not a substitute for reading the files again.

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
| `docs/conventions/domain/authentication.md` | Auth patterns, session management, password handling |
| `docs/conventions/domain/authorization_patterns.md` | Authorization checks, admin constraints, role-based access |
| `docs/conventions/domain/multi_tenancy.md` | Account scoping, tenant isolation, Current attributes |
| `docs/conventions/domain/route_naming.md` | Resource naming, namespace vs scope, nested routes |

**Also read the system doc if deeply modifying a subsystem:**

| System Doc | When to Read |
|-----------|-------------|
| `docs/auth/overview.md` | Changing auth flow, adding providers, session logic |
| `docs/auth/accounts.md` | Changing account model, onboarding, tenant structure |

## After Writing Code — Verify

- [ ] Routes are RESTful and follow naming conventions
- [ ] Account scoping is applied to all tenant-specific queries
- [ ] Auth changes use the custom bcrypt/has_secure_password pattern (not Devise)
- [ ] Current attributes are used correctly for request-scoped context
- [ ] Namespace vs scope chosen correctly for route grouping

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/domain/[files you read]
```
