# frozen_string_literal: true

module AppDemo
  class RevealsController < BaseController
    def index
    end

    def user_card
      @user = User.find(params[:user_id])
    end
  end
end
