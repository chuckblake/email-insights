# frozen_string_literal: true

class AppDemo::UiController < AppDemo::BaseController
  def show
  end

  def user_modal
    @user = User.find(params[:user_id])
  end
end
