# frozen_string_literal: true

module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :current_user, :logged_in?, :impersonating?, :admin_anonymous_mode?
  end

  class_methods do
    def allow_unauthenticated_access(**)
      skip_before_action(:require_authentication, **)
    end

    # For pages that only make sense when signed out (sign in, sign up,
    # password reset request). Skips the auth requirement AND bounces
    # already-signed-in users back to the app.
    def require_unauthenticated_access(**options)
      allow_unauthenticated_access(**options)
      before_action(:redirect_authenticated_users, **options)
    end
  end

  private

  def require_authentication
    resume_session
    if admin_anonymous_mode?
      request_authentication
    elsif !Current.session
      request_authentication
    end
  end

  def resume_session
    Current.impersonated_user = find_impersonated_user
    if session_record = find_session_by_cookie
      Current.session = session_record
    end
  end

  def current_user
    return nil if admin_anonymous_mode?

    Current.user
  end

  def logged_in?
    return false if admin_anonymous_mode?

    Current.session.present?
  end

  def start_new_session_for(user)
    session_record = user.sessions.create!
    Current.session = session_record
    cookies.signed.permanent[:session_id] = {
      value: session_record.id,
      httponly: true,
      same_site: :lax
    }
  end

  def terminate_session
    Current.session&.destroy
    cookies.delete(:session_id)
    stop_impersonating
    exit_admin_anonymous_mode
    Current.session = nil
  end

  def impersonating?
    Current.impersonated_user.present?
  end

  def impersonate(user)
    Current.impersonated_user = user
    session[:impersonated_user_id] = user.id
  end

  def find_impersonated_user
    User.find_by(id: session[:impersonated_user_id]) if session[:impersonated_user_id]
  end

  def stop_impersonating
    Current.impersonated_user = nil
    session.delete(:impersonated_user_id)
  end

  def admin_anonymous_mode?
    session[:admin_anonymous_mode] && Current.true_user&.staff?
  end

  def enter_admin_anonymous_mode
    stop_impersonating
    session[:admin_anonymous_mode] = true
  end

  def exit_admin_anonymous_mode
    session.delete(:admin_anonymous_mode)
  end

  def auto_login_admin_in_dev_mode
    return unless Rails.env.development? && ENV["ADMIN_DEV_MODE"] == "true"
    return if logged_in?

    admin = User.find_by(staff: true)
    start_new_session_for(admin) if admin
  end

  def redirect_authenticated_users
    redirect_to root_path if logged_in?
  end

  # Shared handler for Rails' rate_limit macro:
  #   rate_limit to: 10, within: 3.minutes, only: :create, with: :rate_limit_exceeded
  def rate_limit_exceeded
    respond_to do |format|
      format.html { redirect_back fallback_location: root_path, alert: "Too many attempts. Please try again later." }
      format.json { render json: { error: "Too many attempts. Please try again later." }, status: :too_many_requests }
    end
  end

  def request_authentication
    session[:return_to_url] = request.url
    redirect_to new_session_path, alert: "Please sign in to continue."
  end

  def after_authentication_url
    session.delete(:return_to_url) || root_path
  end

  def find_session_by_cookie
    if id = cookies.signed[:session_id]
      session_record = Session.find_by(id: id)
      # Throttled touch so updated_at means "last seen" — the recurring
      # prune_stale_sessions job deletes sessions inactive for 90+ days.
      session_record.touch if session_record && session_record.updated_at < 1.hour.ago
      session_record
    end
  end
end
