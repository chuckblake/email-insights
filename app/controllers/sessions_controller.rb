# frozen_string_literal: true

class SessionsController < ApplicationController
  layout "publication"
  allow_unauthenticated_access only: [:destroy, :send_magic_link, :magic_login]
  require_unauthenticated_access only: [:new, :create]

  rate_limit to: 10, within: 3.minutes, only: :create, with: :rate_limit_exceeded, name: "sign_in"
  rate_limit to: 10, within: 15.minutes, only: :send_magic_link, with: :rate_limit_exceeded, name: "magic_link"

  def new
  end

  def create
    user = User.find_by(email_address: params[:email_address])

    if user&.authenticate(params[:password])
      start_new_session_for(user)
      redirect_to after_authentication_url, notice: "Signed in successfully."
    else
      redirect_to new_session_path, alert: "Invalid email or password."
    end
  end

  def destroy
    terminate_session
    redirect_to root_path, notice: "Signed out successfully."
  end

  def send_magic_link
    user = User.find_by(email_address: params[:email_address])
    MagicLinkMailer.login_link(user).deliver_later if user
    redirect_to new_session_path, notice: "If that email exists, we sent a login link."
  end

  def magic_login
    user = User.find_by_token_for(:magic_link, params[:token])

    if user
      user.confirm! if user.unconfirmed?
      start_new_session_for(user)
      redirect_to after_authentication_url, notice: "Signed in successfully."
    else
      redirect_to new_session_path, alert: "Invalid or expired link."
    end
  end
end
