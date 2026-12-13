# frozen_string_literal: true

# Registration gates — the two flags every "create account" surface reads:
#
# registrations_open — master switch. false pauses ALL sign-up paths (the
# registration form shows a coming-soon page, the form POSTs bounce to sign-in,
# and the OAuth new-account path is closed). Saved users still sign in. Ships
# false during the beta: the homepage collects early-access emails instead
# (BetaSignupsController). Specs that need open sign-up stub it locally.
Rails.application.config.registrations_open = false

# registrations_invite_only — when true, the registration form requires a
# single-use invite code (created by admins at /admin/invite_codes). OAuth
# sign-INs for existing users are unaffected.
Rails.application.config.registrations_invite_only = false
