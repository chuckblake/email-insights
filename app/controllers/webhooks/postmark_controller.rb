# frozen_string_literal: true

class Webhooks::PostmarkController < ActionController::API
  include ActionController::HttpAuthentication::Basic::ControllerMethods
  wrap_parameters false

  def create
    secret = ENV["POSTMARK_INBOUND_SECRET"]
    return head :service_unavailable if secret.blank?
    authenticated = authenticate_with_http_basic do |user, password|
      user == "postmark" && ActiveSupport::SecurityUtils.secure_compare(password.to_s, secret)
    end
    return head :unauthorized unless authenticated
    return head :unsupported_media_type unless request.media_type == "application/json"

    head Journeys::Inbound.call(request.request_parameters)
  end
end
