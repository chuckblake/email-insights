# frozen_string_literal: true

class AppIdentityController < ActionController::Base
  def show
    render plain: Rails.application.class.module_parent_name
  end
end
