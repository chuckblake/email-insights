# frozen_string_literal: true

class OmniauthSessionsController < ApplicationController
  allow_unauthenticated_access

  def create
    auth = request.env["omniauth.auth"]
    connected_service = ConnectedService.find_by(provider: auth.provider, uid: auth.uid)

    if connected_service
      start_new_session_for(connected_service.user)
    else
      user = User.find_by(email_address: auth.info.email)

      if user
        user.connected_services.create!(provider: auth.provider, uid: auth.uid, data: auth.info.to_h)
      elsif Rails.application.config.registrations_open
        user = User.create_with_account(
          email_address: auth.info.email,
          first_name: auth.info.first_name || auth.info.name&.split(" ")&.first || "User",
          last_name: auth.info.last_name || auth.info.name&.split(" ")&.last || "",
          password: SecureRandom.hex(32),
          confirmed_at: Time.current
        )
        user.connected_services.create!(provider: auth.provider, uid: auth.uid, data: auth.info.to_h)
      else
        # OAuth must not be a sign-up backdoor while registrations are paused:
        # only existing users (by connected service or matching email) get in.
        return redirect_to new_session_path, alert: "Sign-ups are coming soon. OAuth sign-in works for existing accounts only."
      end

      start_new_session_for(user)
    end

    redirect_to after_authentication_url, notice: "Signed in successfully."
  end

  def failure
    redirect_to new_session_path, alert: "Authentication failed: #{params[:message]}"
  end
end
