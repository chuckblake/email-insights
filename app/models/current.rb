# frozen_string_literal: true

class Current < ActiveSupport::CurrentAttributes
  attribute :session
  attribute :impersonated_user
  attribute :admin_editing_enabled
  attribute :ip_address
  attribute :user_agent
  attribute :request_id
  attribute :referrer
  attribute :api_user

  def user
    impersonated_user || true_user
  end

  def true_user
    session&.user
  end
end
