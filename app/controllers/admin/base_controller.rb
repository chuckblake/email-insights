# frozen_string_literal: true

class Admin::BaseController < ApplicationController
  layout "admin"

  allow_unauthenticated_access
  before_action :resume_session
  before_action :authenticate_admin!
  before_action :set_admin_context
  set_icon_theme :tabler

  private

  def authenticate_admin!
    # Staff gate, not role: `staff?` grants operator access to the admin
    # panel; the role enum carries product meaning only.
    redirect_to root_path, alert: "Not authorized." unless Current.true_user&.staff?
  end

  def set_admin_context
    @current_admin_section = controller_name
  end

  helper_method :sidebar_partial
  def sidebar_partial = "admin/shared/sidebar"
end
