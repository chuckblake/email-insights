# frozen_string_literal: true

class AppDemo::BaseController < ApplicationController
  layout "admin"
  allow_unauthenticated_access
  set_icon_theme :tabler

  before_action :ensure_app_demo_enabled

  private

  def ensure_app_demo_enabled
    unless app_demo_enabled?
      raise ActionController::RoutingError, "Not Found"
    end
  end

  helper_method :app_demo_section?
  def app_demo_section? = true

  helper_method :sidebar_partial
  def sidebar_partial = "app_demo/shared/sidebar"
end
