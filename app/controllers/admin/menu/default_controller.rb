# frozen_string_literal: true

class Admin::Menu::DefaultController < Admin::BaseController
  layout false

  def show
    @users = User.order(created_at: :desc).limit(5)
  end
end
