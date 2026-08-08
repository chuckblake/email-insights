---
name: conventions:integrations
description: >-
  Load integration conventions before writing code. Invoke when working with
  external APIs, background jobs (SolidQueue), email/mailers, payments (Stripe),
  analytics (PostHog), webhooks, or AI/LLM features. Triggers on: API client,
  HTTP, webhook, SolidQueue, job, queue, mailer, email, Stripe, payment, checkout,
  PostHog, analytics, tracking, event, AI, LLM, prompt, ruby_llm.
---

# Integration Conventions

Load these conventions before working with external services or background processing.

## Before Writing Code

**Always re-read these docs now, even if you read them earlier in this session.** Long conversations compress earlier context — "already loaded" is not a substitute for reading the files again.

Read the docs relevant to your task:

| Doc | When to Read |
|-----|-------------|
[//]: # AI_SYSTEM_INTEGRATIONS
| `docs/conventions/integrations/ai.md` | AI/LLM client patterns, prompt conventions |
[//]: # /AI_SYSTEM_INTEGRATIONS
| `docs/conventions/integrations/analytics_tracking.md` | PostHog events, GTM, client-side tracking |
| `docs/conventions/integrations/email.md` | Mailers, email templates, delivery configuration |
| `docs/conventions/integrations/external_apis.md` | External API clients, error handling, retries |
| `docs/conventions/integrations/solid_queue_patterns.md` | Error handling, concurrency controls, recurring jobs, queue isolation |
| `docs/conventions/integrations/payments.md` | Stripe checkout, payment flow, webhooks |
| `docs/conventions/integrations/webhooks.md` | Webhook handling, verification, idempotency |

**Also read the system doc for the subsystem you're modifying:**

| System Doc | When to Read |
|-----------|-------------|
[//]: # AI_SYSTEM_SYSDOCS
| `docs/ai/overview.md` | AI system architecture, Ai::Client, model configuration |
| `docs/ai/prompt_engine.md` | PromptEngine usage, prompt versioning |
[//]: # /AI_SYSTEM_SYSDOCS
| `docs/payments/overview.md` | Payment flow, Stripe setup, subscription logic |
| `docs/email.md` | Email delivery, providers, templates |
| `docs/jobs.md` | Job infrastructure, Mission Control dashboard, queue config |
| `docs/analytics.md` | Analytics setup, event taxonomy |

## After Writing Code — Verify

- [ ] Jobs use correct queues and concurrency settings
- [ ] Webhooks verify signatures before processing
- [ ] API clients handle errors per convention (retries, logging, circuit breaking)
- [ ] Mailers follow template and naming conventions
- [ ] Analytics events match the event taxonomy
- [ ] Stripe code uses the checkout flow pattern (not direct charges)

**Output confirmation before proceeding:**

```
Conventions loaded:
  - docs/conventions/integrations/[files you read]
```
