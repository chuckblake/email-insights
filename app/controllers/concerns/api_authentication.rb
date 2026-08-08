# frozen_string_literal: true

# Bearer-token authentication for JSON API controllers. Include in an API base
# controller; the authenticated user is exposed as Current.api_user.
module ApiAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_api!
  end

  private

  def authenticate_api!
    token = extract_bearer_token
    return render_unauthorized unless token

    user = User.find_by_api_key(token)
    return render_unauthorized unless user

    Current.api_user = user
  end

  def extract_bearer_token
    auth_header = request.headers["Authorization"]
    return unless auth_header&.start_with?("Bearer ")
    auth_header.delete_prefix("Bearer ").strip
  end

  def render_unauthorized
    render json: { ok: false, error: "Unauthorized" }, status: :unauthorized
  end
end
