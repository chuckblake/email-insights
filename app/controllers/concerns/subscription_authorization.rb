# frozen_string_literal: true

# Include in controllers that require an active subscription.
# Redirects to billing page if subscription has expired (staff exempted).
module SubscriptionAuthorization
  extend ActiveSupport::Concern

  included do
    before_action :require_active_subscription
  end

  private

  def require_active_subscription
    unless logged_in?
      request_authentication
      return
    end

    # Staff bypass subscription gates; role grants nothing here.
    return if Current.true_user&.staff?
    return unless current_user&.account&.subscription_expired?

    redirect_to settings_billing_path,
                alert: "Your access has expired. Please renew to continue."
  end
end
