# Test-only backdoor for setting Rails session state in system specs.
#
# Cuprite runs a real browser that can't directly manipulate the server-side
# Rails session (stored in an encrypted cookie). This defines a lightweight
# controller and route that only exist in the test environment, allowing
# system specs to establish session state via a simple visit.
#
# Usage in specs:
#   visit test_set_session_path(user_token: "abc", onboarding_step: 2)
#   visit some_protected_path  # now authenticated

# Define the controller inline — no file in app/controllers needed
class TestSessionsController < ApplicationController
  allow_unauthenticated_access

  def set_session
    params.each do |key, value|
      next if %w[controller action].include?(key)
      session[key.to_sym] = value
    end
    head :no_content
  end
end

# Append the route without replacing existing routes
Rails.application.routes.append do
  get "test/set_session", to: "test_sessions#set_session", as: :test_set_session
end
