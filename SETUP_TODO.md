# Setup TODO

Complete these items to finish setting up your app.

## Required
- [ ] Configure at least one LLM API key: `rails credentials:edit -e development`
- [ ] Configure brand: run `/impeccable teach` in Claude Code, then edit `config/brand.yml` (fill in `color_mapping`), then `bin/setup_brand apply`. See `docs/conventions/frontend/brand.md`.

## Optional
- [ ] Stripe API key for payments
- [ ] Sentry DSN for error tracking
- [ ] PostHog API key for analytics
- [ ] GTM Container ID for Google Tag Manager
- [ ] Cloudflare R2 credentials for file storage
- [ ] AWS SES credentials for production email
- [ ] Production admin: seeds only create `admin@example.com` in development/test — after deploying, create a real admin in the production console: `User.create_with_account(email_address: ..., password: ..., role: :admin)`
- [ ] CI/CD: Add `RAILS_MASTER_KEY` to GitHub repo secrets
- [ ] CI/CD: Add `RAILS_TEST_KEY` to GitHub repo secrets
- [ ] App Demo section available at `/app_demo` (development only)

## Verify
Run `bin/validate_setup` to check everything is configured correctly.
