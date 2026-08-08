# frozen_string_literal: true

# Registration gates — the two flags every "create account" surface reads:
#
# registrations_open — master switch. false pauses ALL sign-up paths (the
# registration form shows a coming-soon page, the form POST bounces, and the
# OAuth new-account path is closed). Flip to false for a private beta.
Rails.application.config.registrations_open = true

# registrations_invite_only — when true, the registration form requires a
# single-use invite code (created by admins at /admin/invite_codes). OAuth
# sign-INs for existing users are unaffected.
Rails.application.config.registrations_invite_only = false
