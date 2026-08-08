# frozen_string_literal: true

# The canonical "does my API key work?" endpoint, and the template's example of
# an authenticated JSON API action. New API endpoints: subclass
# Api::V1::BaseController, use the render_ok/render_error envelope, and add a
# row to Api::EndpointCatalog::ENDPOINTS (the drift spec keeps it honest).
class Api::V1::MeController < Api::V1::BaseController
  def show
    render_ok(result: {
      user: {
        email_address: current_user.email_address,
        name: current_user.name
      },
      account: {
        name: current_user.account&.name
      }
    })
  end
end
