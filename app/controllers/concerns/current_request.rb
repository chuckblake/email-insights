# frozen_string_literal: true

# Populates all request-derived Current attributes in one place, on every
# request. Session records capture ip_address/user_agent from Current on
# creation, and request_id/referrer are available for logging and auditing.
module CurrentRequest
  extend ActiveSupport::Concern

  included do
    before_action :set_current_request_details
  end

  private

  def set_current_request_details
    Current.ip_address = request.remote_ip
    Current.user_agent = request.user_agent
    Current.request_id = request.request_id
    Current.referrer = request.referrer
  end
end
