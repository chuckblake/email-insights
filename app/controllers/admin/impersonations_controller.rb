# frozen_string_literal: true

class Admin::ImpersonationsController < Admin::BaseController
  def create
    user = User.find(params[:id])
    impersonate(user)
    redirect_to root_path, notice: "Now impersonating #{user.name}"
  end

  def create_anonymous
    enter_admin_anonymous_mode
    redirect_to root_path
  end

  def destroy
    stop_impersonating
    exit_admin_anonymous_mode
    redirect_to admin_users_path, notice: "Stopped impersonating"
  end
end
