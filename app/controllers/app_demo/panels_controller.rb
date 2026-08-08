# frozen_string_literal: true

module AppDemo
  class PanelsController < BaseController
    def index
    end

    def user_panel
      @user = User.find(params[:user_id])
    end
  end
end
