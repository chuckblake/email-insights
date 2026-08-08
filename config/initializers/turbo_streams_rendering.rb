# frozen_string_literal: true

# Configure Turbo Streams rendering to include helpers
#
# When broadcasting from background jobs, Turbo uses ApplicationController.renderer
# to render partials. By default, this doesn't include:
# - Custom helpers (Admin::IconsHelper, etc.)
# - Route helpers (admin_user_path, etc.)
#
# Admin::IconsHelper provides render_tabler_icon (needed by the icon() dispatcher
# when @icon_theme is :tabler). Admin::TablesHelper provides admin_action_button.
#
# See: https://github.com/hotwired/turbo-rails (Turbo uses ActionController::Renderer)

Rails.application.config.to_prepare do
  # Include Admin helpers in Admin::BaseController (scoped to admin views)
  # This makes them available when Turbo broadcasts render admin partials
  if defined?(Admin::BaseController)
    Admin::BaseController.helper Admin::IconsHelper
    Admin::BaseController.helper Admin::TablesHelper
  end

  # Also include in ApplicationController for broadcasts that don't go through
  # Admin::BaseController (e.g., from background jobs using the default renderer)
  ApplicationController.helper Admin::IconsHelper
  ApplicationController.helper Admin::TablesHelper

  # Route helpers are typically included by default, but ensure they're available
  ApplicationController.helper Rails.application.routes.url_helpers
end
