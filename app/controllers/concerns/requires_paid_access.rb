# frozen_string_literal: true

# Strict gate: requires authentication + account + active subscription.
# Use for controllers/actions that should be completely inaccessible without payment.
module RequiresPaidAccess
  extend ActiveSupport::Concern

  included do
    before_action :require_paid_access
  end

  private

  def require_paid_access
    unless logged_in?
      request_authentication
      return
    end

    # Staff bypass the paywall (operators shouldn't hit it while supporting
    # users); the role enum stays product-meaningful and grants nothing here.
    return if Current.true_user&.staff?

    unless current_user&.account&.paid?
      redirect_to new_payment_path,
                  alert: "This feature requires a paid subscription."
    end
  end
end
