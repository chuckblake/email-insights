# frozen_string_literal: true

# AppDemo is available in development, test, and when explicitly enabled via ENV.
# This flag is used in routes.rb and views to conditionally include demo pages.
#
# Hard stop in production: the demo controllers use unscoped finds and exist for
# local exploration only. If you genuinely need the demo live, delete this guard
# deliberately — don't just set the ENV var.
if Rails.env.production? && ENV["APP_DEMO_ENABLED"].present?
  raise "APP_DEMO_ENABLED must not be set in production — the App Demo section is development-only. " \
        "Remove the env var (or delete this guard in config/initializers/app_demo.rb if you accept the risk)."
end

Rails.application.config.app_demo_enabled =
  Rails.env.development? || Rails.env.test? || ENV["APP_DEMO_ENABLED"].present?

# Make app_demo_enabled? available as a helper in controllers and views.
ActiveSupport.on_load(:action_controller) do
  helper_method :app_demo_enabled?

  private

  def app_demo_enabled?
    Rails.application.config.app_demo_enabled
  end
end
