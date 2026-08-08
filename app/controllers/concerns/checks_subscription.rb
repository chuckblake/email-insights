# frozen_string_literal: true

# Include in controllers where you want to warn users about expiring subscriptions.
# Shows a flash warning when subscription expires within EXPIRY_WARNING_DAYS days.
module ChecksSubscription
  extend ActiveSupport::Concern

  EXPIRY_WARNING_DAYS = 7

  included do
    before_action :check_subscription_expiry
  end

  private

  def check_subscription_expiry
    return unless current_user&.account
    return unless current_user.account.paid?

    days_remaining = current_user.account.days_until_expiry
    return unless days_remaining && days_remaining <= EXPIRY_WARNING_DAYS && days_remaining > 0

    flash.now[:warning] = "Your subscription expires in #{days_remaining} #{'day'.pluralize(days_remaining)}. " \
                          "#{view_context.link_to('Renew now', new_payment_path)}".html_safe
  end
end
