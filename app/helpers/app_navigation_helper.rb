# frozen_string_literal: true

# Drives the top navbar in layouts/application.html.erb.
# Override `app_nav_items` in your app to add primary navigation links.
module AppNavigationHelper
  # Returns an array of hashes: { label:, path:, active_if: (symbol or lambda) }.
  # `active_if` may be a controller name (symbol) or a lambda returning boolean.
  def app_nav_items
    []
    # Example:
    # [
    #   { label: "Dashboard", path: dashboard_path, active_if: :dashboards },
    #   { label: "Pricing", path: site_pricing_path, active_if: ->(c) { c.controller_name == "site" && c.action_name == "pricing" } }
    # ]
  end

  def current_app_nav?(item)
    matcher = item[:active_if]
    case matcher
    when Symbol then controller_name == matcher.to_s
    when Proc   then matcher.call(self)
    else             false
    end
  end
end
