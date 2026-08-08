# frozen_string_literal: true

# Mission Control — Jobs (SolidQueue web dashboard).
#
# The engine is mounted at /jobs behind AdminConstraint in config/routes.rb,
# so authentication/authorization is enforced at the routing layer. Disable
# the engine's built-in HTTP Basic auth so admins don't hit a 401 browser
# prompt — session-based auth from AdminConstraint is sufficient.
#
# NOTE: these settings must be applied at initializer load time, not inside
# `config.after_initialize`. The engine's `before_initialize` copies values
# from `Rails.application.config.mission_control.jobs` into module-level
# mattr_accessors before our initializer runs, and request-time auth checks
# read `MissionControl::Jobs.http_basic_auth_enabled` directly from the
# module. Setting the config hash afterward is a no-op.

if defined?(MissionControl::Jobs)
  MissionControl::Jobs.base_controller_class = "ApplicationController"
  MissionControl::Jobs.http_basic_auth_enabled = false
end
