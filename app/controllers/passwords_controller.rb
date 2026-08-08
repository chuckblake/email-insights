# frozen_string_literal: true

class PasswordsController < ApplicationController
  allow_unauthenticated_access only: [:edit, :update]
  require_unauthenticated_access only: [:new, :create]

  rate_limit to: 10, within: 15.minutes, only: :create, with: :rate_limit_exceeded

  def new
  end

  def create
    user = User.find_by(email_address: params[:email_address])
    PasswordsMailer.reset(user).deliver_later if user
    redirect_to new_session_path, notice: "If that email exists, we sent password reset instructions."
  end

  def edit
    @user = User.find_by_token_for(:password_reset, params[:token])
    redirect_to new_password_path, alert: "Invalid or expired link." unless @user
  end

  def update
    @user = User.find_by_token_for(:password_reset, params[:token])

    if @user&.update(password_params)
      @user.sessions.where.not(id: Current.session&.id).destroy_all
      start_new_session_for(@user)
      redirect_to root_path, notice: "Password updated successfully."
    else
      redirect_to new_password_path, alert: "Invalid or expired link."
    end
  end

  private

  def password_params
    params.require(:user).permit(:password, :password_confirmation)
  end
end
