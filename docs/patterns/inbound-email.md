---
title: "Inbound Email"
description: "SOMEDAY — Action Mailbox shape for reply-to-comment and email-in → LLM pipelines"
category: pattern
status: SOMEDAY
applies_to: [inbound-email, action-mailbox, reply-to, email-ingestion, llm]
last_updated: 2026-07-19
---

# Inbound Email

**SOMEDAY — stub.** No app has needed inbound email yet. This sketches the Action Mailbox shape so the first build starts oriented; promote to PATTERN by building it (extract-from-working-code rule).

Why it belongs in an AI-first template: an email address is the lowest-friction agent interface there is. "Forward it to the app" beats "log in and paste" — and the kernel already has the two halves an email-in pipeline needs: SolidQueue for async processing and `Ai::Client` for extraction/summarization.

## The shape

**Ingress.** Action Mailbox (built into Rails) receives via a provider webhook. Options: SES, SendGrid, Mailgun, Postmark, or Mandrill ingress — pick whichever the app already sends through (kernel outbound is provider-agnostic SMTP; Postmark and SES are the usual fits). Configure `config.action_mailbox.ingress` + the provider's ingress password in credentials; provider forwards to `/rails/action_mailbox/<provider>/inbound_emails`.

**Routing.** `ApplicationMailbox` routes by recipient pattern:

```ruby
class ApplicationMailbox < ActionMailbox::Base
  routing(/^reply-(.+)@/i => :replies)   # reply-to-comment
  routing(/^intake@/i     => :intake)    # email-in → LLM pipeline
end
```

**Reply-to-comment.** Outbound notification mails set `reply_to` to a signed address minted with `Rails.application.message_verifier` (e.g. `reply-#{signed_id}@emailinsights.com`) encoding the record + author. `RepliesMailbox` verifies the signature, finds the record *within its account scope*, strips quoted trailers, creates the comment as the verified author. Bad/expired signature → `bounce_with` a polite mailer.

**Email-in → LLM.** `IntakeMailbox` matches sender to a user/account (unknown sender → bounce), persists an `InboundEmail`-shaped record (account_id, from, subject, body, attachments via Active Storage) and enqueues a job (id, idempotent, tagged — the job idiom) that calls `Ai::Client` to extract/classify/summarize into domain records.

## When promoted to PATTERN, this doc must gain

Exact ingress setup for the chosen provider, the signed-address mailer diff, the mailbox classes, the intake migration, spam/loop guards (auto-reply detection, size caps), and the test suite (`ActionMailbox::TestHelper` — `receive_inbound_email_from_mail` specs per route, plus the unauthorized/unknown-sender bounce cases).

## Related patterns

- [ai-capability.md](ai-capability.md) — the LLM side of the intake pipeline (parallel PR)
- [background-jobs.md](background-jobs.md) — every mailbox hands off to a job
- `docs/email.md` — the outbound stack this plugs into
