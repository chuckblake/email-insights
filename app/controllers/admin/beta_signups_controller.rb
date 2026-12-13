# frozen_string_literal: true

class Admin::BetaSignupsController < Admin::BaseController
  def index
    @beta_signups = BetaSignup.order(created_at: :desc, id: :desc)
  end
end
