# frozen_string_literal: true

# Configure PromptEngine hooks here.
#
# Lock the admin UI behind authentication:
#
# ActiveSupport.on_load(:prompt_engine_application_controller) do
#   before_action :authenticate_admin!
# end
#
# Override default providers or add middleware:
#
# PromptEngine::Engine.middleware.use(Rack::Auth::Basic) do |username, password|
#   # secure credential comparison here
# end
