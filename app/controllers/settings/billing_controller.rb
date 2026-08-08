# frozen_string_literal: true

class Settings::BillingController < Settings::BaseController
  def show
    @user = current_user
    @account = current_user.account
    @payments = @account&.payments&.order(created_at: :desc) || []
    @latest_payment = @payments.find(&:completed?)
  end
end
